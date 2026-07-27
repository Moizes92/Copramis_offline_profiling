import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/services/endpoints/api_endpoints.dart';
import '../../../core/services/storage/secure_storage_service.dart';
import '../models/stock_schedule_models.dart';

class StockScheduleRepository {
  StockScheduleRepository({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;
  final _storage = SecureStorageService();

  Future<Map<String, String>> get _headers async {
    final token = await _storage.ensureValidToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<List<StockScheduleEntry>> getSchedules() async {
    final response = await _client.get(
      Uri.parse(ApiEndpoints.stockTraceability.schedules),
      headers: await _headers,
    );
    if (response.statusCode != 200) {
      throw StateError('Failed to load schedules');
    }
    final body = _object(response.body);
    final data = body['data'];
    final items = data is List
        ? data
        : data is Map
        ? (data['content'] ?? data['items'] ?? data['data'] ?? const [])
        : const [];
    if (items is! List) return const [];
    return items
        .whereType<Map>()
        .map(
          (item) =>
              StockScheduleEntry.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<StockScheduleEntry> create(StockScheduleEntry entry) async {
    final response = await _client.post(
      Uri.parse(ApiEndpoints.stockTraceability.schedules),
      headers: await _headers,
      body: jsonEncode({'schedule': entry.toPayload()}),
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw StateError('Failed to create schedule');
    }
    final data = _object(response.body)['data'];
    return data is Map
        ? StockScheduleEntry.fromJson(Map<String, dynamic>.from(data))
        : entry;
  }

  Future<List<StockScheduleLocation>> getLocations(
    String level, {
    String? regionId,
    String? districtId,
    String? councilId,
    String? wardId,
  }) async {
    final query = <String, String>{'level': level};
    if (regionId != null) query['regionId'] = regionId;
    if (districtId != null) query['districtId'] = districtId;
    if (councilId != null) query['councilId'] = councilId;
    if (wardId != null) query['wardId'] = wardId;
    final uri = Uri.parse(
      ApiEndpoints.stockTraceability.locations,
    ).replace(queryParameters: query);
    final response = await _client.get(uri, headers: await _headers);
    if (response.statusCode != 200) {
      throw StateError('Failed to load locations');
    }
    final data = _object(response.body)['data'];
    final items = data is List
        ? data
        : data is Map
        ? (data['content'] ?? data['items'] ?? data['data'] ?? const [])
        : const [];
    if (items is! List) return const [];
    return items
        .whereType<Map>()
        .map(
          (item) =>
              StockScheduleLocation.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Map<String, dynamic> _object(String value) {
    final decoded = jsonDecode(value);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : const {};
  }
}
