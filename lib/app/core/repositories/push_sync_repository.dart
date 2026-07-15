import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:retry/retry.dart';

import '../config/environment_config.dart';
import '../models/sync/push_sync_models.dart';
import '../services/storage/secure_storage_service.dart';

/// Repository for push sync API operations.
///
/// Portal realm uses the legacy agent-scoped upload endpoints. Backoffice/staff
/// realm uses the staff/BBT security-context upload endpoints.
class PushSyncRepository {
  PushSyncRepository({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final _storage = SecureStorageService();
  static const _timeout = Duration(seconds: 60);
  static const _portalBasePath = '/certification/portal/api/v1/offline/upload';
  static const _staffBasePath = '/certification/backoffice/api/v1/offline/upload';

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
      delayFactor: Duration(seconds: 2),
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

  Future<PushSyncResponse> submitBatch({
    required List<OfflineApplicationPayload> applications,
    String? agentId,
  }) async {
    final url = _uploadUrl(agentId);
    final body = jsonEncode(applications.map((a) => a.toJson()).toList());
    debugPrint('[PushSyncRepo] POST $url');
    debugPrint(
      '[PushSyncRepo] Uploading ${applications.length} offline application(s)',
    );

    http.Response response;
    try {
      response = await _withTokenRetry(
        (h) => _retryRequest(
          () => _client
              .post(Uri.parse(url), headers: h, body: body)
              .timeout(_timeout),
        ),
      );
    } on SocketException catch (e) {
      throw PushSyncException(
        'Network error: $e',
        0,
        isRecoverable: true,
        operation: 'upload',
      );
    } on TimeoutException {
      throw PushSyncException(
        'Request timed out',
        0,
        isRecoverable: true,
        operation: 'upload',
      );
    }

    _logBackendResponse('Upload', url, response);

    if (response.statusCode == 500 || response.statusCode == 503) {
      final msg =
          _extractErrorMessage(response.body) ??
          'Server error (${response.statusCode})';
      throw PushSyncException(
        msg,
        response.statusCode,
        isRecoverable: true,
        operation: 'upload',
        responseBody: response.body,
      );
    }

    if (response.statusCode != 200 && response.statusCode != 202) {
      final msg =
          _messageForStatus(response.statusCode, response.body) ??
          'Failed to submit batch (${response.statusCode})';
      throw PushSyncException(msg, response.statusCode, isRecoverable: false);
    }

    return PushSyncResponse.fromJson(_decodeJsonObject(response.body));
  }

  Future<PushStatusResponse> checkStatus({
    required String sessionId,
    String? agentId,
  }) async {
    final url = _statusUrl(sessionId, agentId);
    debugPrint('[PushSyncRepo] GET $url');

    http.Response response;
    try {
      response = await _withTokenRetry(
        (h) => _client.get(Uri.parse(url), headers: h).timeout(_timeout),
      );
    } on SocketException catch (e) {
      throw PushSyncException(
        'Network error: $e',
        0,
        isRecoverable: true,
        operation: 'status_check',
      );
    } on TimeoutException {
      throw PushSyncException(
        'Status check timed out',
        0,
        isRecoverable: true,
        operation: 'status_check',
      );
    }

    _logBackendResponse('Status', url, response);

    if (response.statusCode == 500 || response.statusCode == 503) {
      final msg =
          _extractErrorMessage(response.body) ??
          'Server error (${response.statusCode})';
      throw PushSyncException(
        msg,
        response.statusCode,
        isRecoverable: true,
        operation: 'status_check',
        responseBody: response.body,
      );
    }

    if (response.statusCode != 200) {
      final msg =
          _messageForStatus(response.statusCode, response.body) ??
          'Failed to check status (${response.statusCode})';
      throw PushSyncException(msg, response.statusCode, isRecoverable: false);
    }

    return PushStatusResponse.fromJson(_decodeJsonObject(response.body));
  }

  String _uploadUrl(String? agentId) {
    if (!_isPortal) return '$_baseUrl/applications';
    if (agentId == null || agentId.isEmpty) {
      throw const PushSyncException(
        'Agent is required for portal upload',
        0,
        isRecoverable: false,
        operation: 'upload',
      );
    }
    return '$_baseUrl/applications/$agentId';
  }

  String _statusUrl(String sessionId, String? agentId) {
    if (!_isPortal) return '$_baseUrl/session-status/$sessionId';
    if (agentId == null || agentId.isEmpty) {
      throw const PushSyncException(
        'Agent is required for portal status check',
        0,
        isRecoverable: false,
        operation: 'status_check',
      );
    }
    return '$_baseUrl/session-status/$sessionId/$agentId';
  }

  void dispose() => _client.close();

  String? _messageForStatus(int statusCode, String body) {
    if (statusCode == 403 && !_isPortal) {
      return 'Your account is not assigned to a staff/BBT profiling operation.';
    }
    return _extractErrorMessage(body);
  }

  String? _extractErrorMessage(String body) {
    try {
      final json = _decodeJsonObject(body);
      return _extractErrorMessageFromJson(json);
    } catch (_) {
      return null;
    }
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

  Map<String, dynamic> _decodeJsonObject(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      // Throw a repository-specific exception below.
    }
    throw const PushSyncException(
      'Invalid response from server',
      0,
      isRecoverable: true,
    );
  }

  void _logBackendResponse(
    String operation,
    String url,
    http.Response response,
  ) {
    debugPrint('[PushSyncRepo] $operation response from $url');
    debugPrint('[PushSyncRepo] HTTP ${response.statusCode}');

    try {
      final json = jsonDecode(response.body);
      if (json is Map<String, dynamic>) {
        final message = _extractErrorMessageFromJson(json) ?? 'No message';
        debugPrint('[PushSyncRepo] Backend message: $message');

        final sessionId = json['sessionId'] ?? json['session_id'];
        if (sessionId != null) {
          debugPrint('[PushSyncRepo] Session ID: $sessionId');
        }
        return;
      }
    } catch (_) {
      // Fall through to a redacted size-only message for non-JSON replies.
    }

    debugPrint(
      '[PushSyncRepo] Backend body: [redacted, ${response.body.length} chars]',
    );
  }
}

/// Exception thrown by [PushSyncRepository]
class PushSyncException implements Exception {
  final String message;
  final int statusCode;
  final bool isRecoverable;
  final String operation;
  final String? responseBody;

  const PushSyncException(
    this.message,
    this.statusCode, {
    this.isRecoverable = false,
    this.operation = 'sync',
    this.responseBody,
  });

  String get userFriendlyMessage {
    if (statusCode == 500) {
      if (!_isGenericServerError) return message;
      return operation == 'upload'
          ? 'Server error during upload. Please try again.'
          : 'Server error while checking status. Please try again.';
    }
    if (statusCode == 503) {
      if (!_isGenericServerError) return message;
      return 'Service temporarily unavailable. Please try again in a few minutes.';
    }
    if (statusCode == 0 && message.contains('Network')) {
      return 'Network connection failed. Check your internet and try again.';
    }
    if (statusCode == 0 && message.contains('timed out')) {
      return operation == 'upload'
          ? 'Upload request timed out. Check your connection and try again.'
          : 'Status check timed out. Your data may have been uploaded successfully.';
    }
    return message;
  }

  bool get _isGenericServerError => message.startsWith('Server error (');

  @override
  String toString() => userFriendlyMessage;
}
