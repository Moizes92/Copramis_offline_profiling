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
  static const _portalBasePath = '/traceability/portal/api/v1';
  static const _backofficeBasePath = '/traceability/backoffice/api/v1';
  static const _eventCategories = ['PRE_HARVEST', 'HARVEST', 'POST_HARVEST'];

  bool get _isPortal => EnvironmentConfig.isPortalRealm;
  String get _baseUrl =>
      '${EnvironmentConfig.baseUrl}${_isPortal ? _portalBasePath : _backofficeBasePath}';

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
    if (_isPortal) return _getPortalOfflineConfig();
    return _getBackofficeOfflineConfig();
  }

  Future<List<Map<String, dynamic>>> _getPortalOfflineConfig() async {
    final url = '$_baseUrl/event-types/offline-config';
    debugPrint('[StockTraceRepo] ==========================================');
    debugPrint('[StockTraceRepo] PULL PORTAL STOCK OFFLINE CONFIG');
    debugPrint('[StockTraceRepo] GET $url');
    debugPrint('[StockTraceRepo] ==========================================');

    final json = await _getApiJson(url, fallbackMessage: 'Failed to pull stock config');
    final data = json['data'];
    if (data is! List) {
      throw const StockTraceabilityException('Invalid stock config response');
    }
    return _parseConfigCategories(data);
  }

  Future<List<Map<String, dynamic>>> _getBackofficeOfflineConfig() async {
    debugPrint('[StockTraceRepo] ==========================================');
    debugPrint('[StockTraceRepo] PULL BACKOFFICE STOCK CONFIG');
    debugPrint('[StockTraceRepo] ==========================================');

    final categories = <Map<String, dynamic>>[];
    for (final category in _eventCategories) {
      final eventsUrl = '$_baseUrl/event-types/by-category/$category';
      final eventsJson = await _getApiJson(
        eventsUrl,
        fallbackMessage: 'Failed to pull $category event types',
      );
      final events = eventsJson['data'];
      if (events is! List) {
        throw StockTraceabilityException('Invalid $category event response');
      }

      final details = <Map<String, dynamic>>[];
      for (final event in events.whereType<Map<String, dynamic>>()) {
        final code = _firstString(event, const ['eventCode', 'eventTypeCode', 'code']);
        if (code == null || code.isEmpty) continue;
        final detailUrl = '$_baseUrl/event-types/$code/details';
        final detailJson = await _getApiJson(
          detailUrl,
          fallbackMessage: 'Failed to pull event details for $code',
        );
        final detail = detailJson['data'];
        if (detail is Map<String, dynamic>) details.add(detail);
      }

      categories.add({
        'category': category,
        'categoryName': _categoryName(category),
        'description': _categoryDescription(category),
        'events': details,
      });
    }

    final eventCount = categories.fold<int>(
      0,
      (sum, category) => sum + ((category['events'] as List?)?.length ?? 0),
    );
    debugPrint(
      '[StockTraceRepo] Parsed backoffice config: ${categories.length} categories, $eventCount events',
    );
    return categories;
  }

  Future<Map<String, dynamic>> pushCropEvent(
    Map<String, dynamic> payload,
  ) async {
    final url = _isPortal
        ? '$_baseUrl/offline-sync/crop-events'
        : '$_baseUrl/crop-events';
    final body = _isPortal ? payload : _toBackofficeCropEventRequest(payload);

    debugPrint('[StockTraceRepo] ==========================================');
    debugPrint(_isPortal
        ? '[StockTraceRepo] PUSH PORTAL STOCK EVENT'
        : '[StockTraceRepo] PUSH BACKOFFICE STOCK EVENT');
    debugPrint('[StockTraceRepo] POST $url');
    _debugPrintJson('[StockTraceRepo] Payload', body);
    debugPrint('[StockTraceRepo] ==========================================');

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

    if (!_isPortal) {
      await _submitBackofficeFormsIfNeeded(payload, json);
    }

    debugPrint('[StockTraceRepo] Push accepted by server');
    return json;
  }


  Future<void> _submitBackofficeFormsIfNeeded(
    Map<String, dynamic> originalPayload,
    Map<String, dynamic> createResponse,
  ) async {
    final forms = originalPayload['forms'];
    if (forms is! List || forms.isEmpty) return;

    final data = createResponse['data'];
    final cropEventId = data is Map<String, dynamic> ? data['id'] as String? : null;
    if (cropEventId == null || cropEventId.isEmpty) {
      throw const StockTraceabilityException(
        'Backoffice crop event was created but no event ID was returned for form upload',
      );
    }

    final eventCode = originalPayload['eventCode'] as String?;
    if (eventCode == null || eventCode.isEmpty) {
      throw const StockTraceabilityException(
        'Event code is required to upload backoffice form data',
      );
    }

    final eventTypeId = await _getBackofficeEventTypeId(eventCode);
    final url = '$_baseUrl/event-types/$eventTypeId/form-submissions';
    final body = {
      'cropEventId': cropEventId,
      'forms': forms,
    };

    debugPrint('[StockTraceRepo] POST $url');
    _debugPrintJson('[StockTraceRepo] Form payload', body);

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

    debugPrint('[StockTraceRepo] Form response HTTP ${response.statusCode}');
    _debugPrintJson('[StockTraceRepo] Form response body', response.body);

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw StockTraceabilityException(
        _extractErrorMessage(response.body) ?? 'Failed to upload stock form data',
        response.statusCode,
        response.statusCode >= 500,
      );
    }

    final json = _decodeJsonObject(response.body);
    if (json['success'] == false) {
      throw StockTraceabilityException(
        _extractErrorMessageFromJson(json) ?? 'Stock form data was rejected',
        response.statusCode,
      );
    }
  }

  Future<String> _getBackofficeEventTypeId(String eventCode) async {
    final url = '$_baseUrl/event-types/by-code/$eventCode';
    final json = await _getApiJson(
      url,
      fallbackMessage: 'Failed to resolve event type for $eventCode',
    );
    final data = json['data'];
    if (data is Map<String, dynamic>) {
      final id = data['id'];
      if (id is String && id.isNotEmpty) return id;
    }
    throw StockTraceabilityException('Event type not found for $eventCode');
  }

  Future<Map<String, dynamic>> _getApiJson(
    String url, {
    required String fallbackMessage,
  }) async {
    debugPrint('[StockTraceRepo] GET $url');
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

  List<Map<String, dynamic>> _parseConfigCategories(List<dynamic> data) {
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

  Map<String, dynamic> _toBackofficeCropEventRequest(
    Map<String, dynamic> payload,
  ) {
    final event = <String, dynamic>{
      'eventCode': payload['eventCode'],
      'eventTypeCode': payload['eventCode'],
      'eventDate': payload['eventDate'],
      'notes': payload['notes'],
      'growerId': payload['growerId'],
      'farmId': payload['farmId'],
      'cropId': payload['cropId'],
      'latitude': payload['latitude'],
      'longitude': payload['longitude'],
      'photoUrl': payload['photoUrl'],
    }..removeWhere((key, value) => value == null);

    return {
      'event': event,
      'traceabilityMasterId': payload['traceabilityMasterId'],
      'traceCode': payload['traceCode'],
      'activities': payload['activities'],
    }..removeWhere((key, value) {
        if (value == null) return true;
        if (value is List && value.isEmpty) return true;
        return false;
      });
  }

  String? _firstString(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  String _categoryName(String category) => switch (category) {
    'PRE_HARVEST' => 'Pre Harvest',
    'HARVEST' => 'Harvest',
    'POST_HARVEST' => 'Post Harvest',
    _ => category,
  };

  String _categoryDescription(String category) => switch (category) {
    'PRE_HARVEST' =>
      'Pre-harvest traceability configuration, events, activities, operation methods, and forms.',
    'HARVEST' =>
      'Harvest traceability configuration, events, activities, operation methods, and forms.',
    'POST_HARVEST' =>
      'Post-harvest traceability configuration, events, activities, operation methods, and forms.',
    _ => '',
  };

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

