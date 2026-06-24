import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:retry/retry.dart';

import '../../../core/config/environment_config.dart';
import '../../../core/services/storage/secure_storage_service.dart';

class StockTraceabilityRepository {
  StockTraceabilityRepository({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;
  final _storage = SecureStorageService();
  static const _timeout = Duration(seconds: 45);
  static const _basePath = '/traceability/portal/api/v1';

  String get _baseUrl => '${EnvironmentConfig.baseUrl}$_basePath';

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
    final url = '$_baseUrl/event-types/offline-config';
    debugPrint('[StockTraceRepo] ==========================================');
    debugPrint('[StockTraceRepo] PULL STOCK OFFLINE CONFIG');
    debugPrint('[StockTraceRepo] GET $url');
    debugPrint('[StockTraceRepo] ==========================================');
    final http.Response response;
    try {
      response = await _withTokenRetry(
        (headers) => _retryRequest(
          () => _client.get(Uri.parse(url), headers: headers).timeout(_timeout),
        ),
      );
    } on SocketException catch (e) {
      debugPrint('[StockTraceRepo] Network error while pulling config: $e');
      throw StockTraceabilityException('Network error: $e', 0, true);
    } on TimeoutException {
      debugPrint('[StockTraceRepo] Timeout while pulling config');
      throw const StockTraceabilityException('Request timed out', 0, true);
    }

    debugPrint('[StockTraceRepo] Pull response HTTP ${response.statusCode}');
    _debugPrintJson('[StockTraceRepo] Pull response body', response.body);

    if (response.statusCode != 200) {
      throw StockTraceabilityException(
        _extractErrorMessage(response.body) ?? 'Failed to pull stock config',
        response.statusCode,
      );
    }

    final json = _decodeJsonObject(response.body);
    if (json['success'] == false) {
      throw StockTraceabilityException(
        _extractErrorMessageFromJson(json) ?? 'Failed to pull stock config',
        response.statusCode,
      );
    }

    final data = json['data'];
    if (data is! List) {
      throw const StockTraceabilityException('Invalid stock config response');
    }
    final categories = data.whereType<Map<String, dynamic>>().toList();
    final eventCount = categories.fold<int>(
      0,
      (sum, category) => sum + ((category['events'] as List?)?.length ?? 0),
    );
    debugPrint(
      '[StockTraceRepo] Parsed config: ${categories.length} categories, $eventCount events',
    );
    return categories;
  }

  Future<Map<String, dynamic>> pushCropEvent(
    Map<String, dynamic> payload,
  ) async {
    final url = '$_baseUrl/offline-sync/crop-events';
    debugPrint('[StockTraceRepo] ==========================================');
    debugPrint('[StockTraceRepo] PUSH STOCK EVENT');
    debugPrint('[StockTraceRepo] POST $url');
    _debugPrintJson('[StockTraceRepo] Payload', payload);
    debugPrint('[StockTraceRepo] ==========================================');
    final http.Response response;
    try {
      response = await _withTokenRetry(
        (headers) => _retryRequest(
          () => _client
              .post(Uri.parse(url), headers: headers, body: jsonEncode(payload))
              .timeout(_timeout),
        ),
      );
    } on SocketException catch (e) {
      debugPrint('[StockTraceRepo] Network error while pushing event: $e');
      throw StockTraceabilityException('Network error: $e', 0, true);
    } on TimeoutException {
      debugPrint('[StockTraceRepo] Timeout while pushing event');
      throw const StockTraceabilityException('Request timed out', 0, true);
    }

    debugPrint('[StockTraceRepo] Push response HTTP ${response.statusCode}');
    _debugPrintJson('[StockTraceRepo] Push response body', response.body);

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
    debugPrint('[StockTraceRepo] Push accepted by server');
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

  void _debugPrintJson(String label, Object? value) {
    Object? printableValue = value;
    if (value is String) {
      try {
        printableValue = jsonDecode(value);
      } catch (_) {
        _debugPrintLong(label, value);
        return;
      }
    }

    const encoder = JsonEncoder.withIndent('  ');
    _debugPrintLong(label, encoder.convert(printableValue));
  }

  void _debugPrintLong(String label, String value) {
    const chunkSize = 900;
    if (value.isEmpty) {
      debugPrint('$label: <empty>');
      return;
    }
    debugPrint('$label:');
    for (var start = 0; start < value.length; start += chunkSize) {
      final end = (start + chunkSize < value.length)
          ? start + chunkSize
          : value.length;
      final part = value.substring(start, end);
      final chunk = (start ~/ chunkSize) + 1;
      debugPrint('[StockTraceRepo] JSON [$chunk]: $part');
    }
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
