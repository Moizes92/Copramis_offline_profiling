import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiLogger {
  const ApiLogger._();

  static const int defaultMaxBodyLength = 1200;
  static const int noTruncation = -1;
  static const _sensitiveKeys = {
    'access_token',
    'refresh_token',
    'id_token',
    'token',
    'password',
    'client_secret',
    'authorization',
  };

  static void logRequest(String source, String method, String url) {
    debugPrint('[$source] $method $url');
  }

  static void logResponse(
    String source,
    http.Response response, {
    int maxBodyLength = defaultMaxBodyLength,
  }) {
    final body = _redactedBody(response.body);
    if (maxBodyLength == noTruncation) {
      _logFullResponse(source, response.statusCode, body);
      return;
    }
    debugPrint(
      '[$source] RESPONSE ${response.statusCode}: ${_truncate(body, maxBodyLength)}',
    );
  }

  static void _logFullResponse(String source, int statusCode, String body) {
    const chunkSize = 900;
    if (body.isEmpty) {
      debugPrint('[$source] RESPONSE $statusCode: <empty>');
      return;
    }

    final totalChunks = (body.length / chunkSize).ceil();
    debugPrint(
      '[$source] RESPONSE $statusCode: full body ($totalChunks chunk(s))',
    );
    for (var start = 0; start < body.length; start += chunkSize) {
      final end = start + chunkSize < body.length
          ? start + chunkSize
          : body.length;
      final chunk = (start ~/ chunkSize) + 1;
      debugPrint(
        '[$source] RESPONSE $statusCode [$chunk/$totalChunks]: ${body.substring(start, end)}',
      );
    }
  }

  static String _redactedBody(String body) {
    if (body.trim().isEmpty) return '<empty>';

    try {
      final decoded = jsonDecode(body);
      return jsonEncode(_redact(decoded));
    } catch (_) {
      return body.replaceAll(RegExp(r'\s+'), ' ').trim();
    }
  }

  static Object? _redact(Object? value) {
    if (value is Map) {
      return value.map((key, child) {
        final stringKey = key.toString();
        if (_sensitiveKeys.contains(stringKey.toLowerCase())) {
          return MapEntry(key, '[redacted]');
        }
        return MapEntry(key, _redact(child));
      });
    }

    if (value is List) {
      return value.map(_redact).toList();
    }

    return value;
  }

  static String _truncate(String value, int maxLength) {
    if (maxLength == noTruncation) return value;
    if (value.length <= maxLength) return value;
    final hidden = value.length - maxLength;
    return '${value.substring(0, maxLength)}... [truncated $hidden chars]';
  }
}
