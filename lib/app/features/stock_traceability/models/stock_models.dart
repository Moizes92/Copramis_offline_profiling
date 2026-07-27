import 'dart:convert';

class StockCategory {
  const StockCategory({
    required this.category,
    required this.categoryName,
    this.description,
    this.eventCount = 0,
  });

  final String category;
  final String categoryName;
  final String? description;
  final int eventCount;

  factory StockCategory.fromJson(Map<String, dynamic> json) {
    return StockCategory(
      category: json['category'] as String? ?? '',
      categoryName: json['categoryName'] as String? ?? '',
      description: json['description'] as String?,
      eventCount: (json['events'] as List?)?.length ?? 0,
    );
  }

  factory StockCategory.fromDb(Map<String, dynamic> row) {
    return StockCategory(
      category: row['category'] as String? ?? '',
      categoryName: row['category_name'] as String? ?? '',
      description: row['description'] as String?,
      eventCount: row['event_count'] as int? ?? 0,
    );
  }
}

class StockEventType {
  const StockEventType({
    required this.id,
    required this.eventCode,
    required this.eventName,
    required this.category,
    this.description,
    this.activityCount = 0,
    this.formCount = 0,
    this.totalSubmissions = 0,
    this.pendingCount = 0,
    this.syncedCount = 0,
    this.failedCount = 0,
    this.lastFilledAt,
  });

  final String id;
  final String eventCode;
  final String eventName;
  final String category;
  final String? description;
  final int activityCount;
  final int formCount;
  final int totalSubmissions;
  final int pendingCount;
  final int syncedCount;
  final int failedCount;
  final String? lastFilledAt;

  factory StockEventType.fromJson(Map<String, dynamic> json) {
    return StockEventType(
      id: json['id'] as String? ?? '',
      eventCode: json['eventCode'] as String? ?? '',
      eventName: json['eventName'] as String? ?? '',
      description: json['description'] as String?,
      category: json['category'] as String? ?? '',
      activityCount: (json['activities'] as List?)?.length ?? 0,
      formCount: (json['forms'] as List?)?.length ?? 0,
    );
  }

  factory StockEventType.fromDb(Map<String, dynamic> row) {
    return StockEventType(
      id: row['id'] as String? ?? '',
      eventCode: row['event_code'] as String? ?? '',
      eventName: row['event_name'] as String? ?? '',
      description: row['description'] as String?,
      category: row['category'] as String? ?? '',
      activityCount: row['activity_count'] as int? ?? 0,
      formCount: row['form_count'] as int? ?? 0,
      totalSubmissions: row['total_submissions'] as int? ?? 0,
      pendingCount: row['pending_count'] as int? ?? 0,
      syncedCount: row['synced_count'] as int? ?? 0,
      failedCount: row['failed_count'] as int? ?? 0,
      lastFilledAt: row['last_filled_at'] as String?,
    );
  }
}

class StockActivity {
  const StockActivity({
    required this.id,
    required this.activityName,
    this.description,
    this.methods = const [],
  });

  final String id;
  final String activityName;
  final String? description;
  final List<StockOperationMethod> methods;

  factory StockActivity.fromJson(Map<String, dynamic> json) {
    return StockActivity(
      id: json['id'] as String? ?? '',
      activityName: json['activityName'] as String? ?? '',
      description: json['description'] as String?,
      methods: ((json['operationMethods'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(StockOperationMethod.fromJson)
          .toList(),
    );
  }

  factory StockActivity.fromDb(
    Map<String, dynamic> row,
    List<StockOperationMethod> methods,
  ) {
    return StockActivity(
      id: row['id'] as String? ?? '',
      activityName: row['activity_name'] as String? ?? '',
      description: row['description'] as String?,
      methods: methods,
    );
  }
}

class StockOperationMethod {
  const StockOperationMethod({
    required this.id,
    required this.methodName,
    this.description,
    this.activityTypeId,
  });

  final String id;
  final String methodName;
  final String? description;
  final String? activityTypeId;

  factory StockOperationMethod.fromJson(Map<String, dynamic> json) {
    return StockOperationMethod(
      id: json['id'] as String? ?? '',
      methodName: json['methodName'] as String? ?? '',
      description: json['description'] as String?,
      activityTypeId: json['activityTypeId'] as String?,
    );
  }

  factory StockOperationMethod.fromDb(Map<String, dynamic> row) {
    return StockOperationMethod(
      id: row['id'] as String? ?? '',
      methodName: row['method_name'] as String? ?? '',
      description: row['description'] as String?,
      activityTypeId: row['activity_id'] as String?,
    );
  }
}

class StockFormConfig {
  const StockFormConfig({
    required this.formNo,
    required this.name,
    required this.fields,
    this.cropId,
  });

  final int formNo;
  final String name;
  final String? cropId;
  final List<StockFormField> fields;

  factory StockFormConfig.fromJson(Map<String, dynamic> json) {
    final formNo = _parseInt(json['formNo'], fallback: 1);
    return StockFormConfig(
      name: json['name'] as String? ?? 'Event Form',
      formNo: formNo,
      cropId: json['cropId']?.toString(),
      fields: ((json['fields'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((field) => StockFormField.fromJson(field, formNo: formNo))
          .toList(),
    );
  }
}

class StockFormField {
  const StockFormField({
    required this.name,
    required this.label,
    required this.type,
    this.required = false,
    this.options,
    this.validation,
    this.formNo = 1,
  });

  final String name;
  final String label;
  final String type;
  final bool required;
  final dynamic options;
  final dynamic validation;
  final int formNo;

  factory StockFormField.fromJson(Map<String, dynamic> json, {int formNo = 1}) {
    return StockFormField(
      name: json['name']?.toString() ?? '',
      label: json['label']?.toString() ?? json['name']?.toString() ?? '',
      type: _normalizeFieldType(json['type']),
      required: _parseBool(json['required']),
      options: _normalizeOptions(json['options']),
      validation: json['validation'],
      formNo: formNo,
    );
  }

  factory StockFormField.fromDb(Map<String, dynamic> row) {
    return StockFormField(
      name: row['name'] as String? ?? '',
      label: row['label'] as String? ?? '',
      type: _normalizeFieldType(row['field_type']),
      required: (row['required'] as int? ?? 0) == 1,
      options: _decodeJson(row['options_json']),
      validation: _decodeJson(row['validation_json']),
      formNo: row['form_no'] as int? ?? 1,
    );
  }
}

class StockSubmissionSummary {
  const StockSubmissionSummary({
    required this.id,
    required this.submissionId,
    required this.eventTypeId,
    required this.eventCode,
    required this.eventName,
    required this.category,
    required this.eventDate,
    required this.syncStatus,
    required this.createdAt,
    this.growerName,
    this.traceCode,
    this.traceabilityMasterId,
    this.notes,
    this.errorMessage,
  });

  final int id;
  final String submissionId;
  final String eventTypeId;
  final String eventCode;
  final String eventName;
  final String category;
  final String eventDate;
  final String syncStatus;
  final String createdAt;
  final String? growerName;
  final String? traceCode;
  final String? traceabilityMasterId;
  final String? notes;
  final String? errorMessage;

  factory StockSubmissionSummary.fromDb(Map<String, dynamic> row) {
    return StockSubmissionSummary(
      id: row['id'] as int,
      submissionId: row['submission_id'] as String? ?? '',
      eventTypeId: row['event_type_id'] as String? ?? '',
      eventCode: row['event_code'] as String? ?? '',
      eventName: row['event_name'] as String? ?? '',
      category: row['category'] as String? ?? '',
      eventDate: row['event_date'] as String? ?? '',
      syncStatus: row['sync_status'] as String? ?? 'PENDING',
      createdAt: row['created_at'] as String? ?? '',
      growerName: row['grower_name'] as String?,
      traceCode: row['trace_code'] as String?,
      traceabilityMasterId: row['traceability_master_id'] as String?,
      notes: row['notes'] as String?,
      errorMessage: row['error_message'] as String?,
    );
  }
}

class StockCounts {
  const StockCounts({
    this.pending = 0,
    this.synced = 0,
    this.failed = 0,
    this.total = 0,
  });

  final int pending;
  final int synced;
  final int failed;
  final int total;
}

class StockSubmissionDraft {
  const StockSubmissionDraft({
    required this.eventTypeId,
    required this.eventCode,
    required this.eventDate,
    required this.formDataByNo,
    this.traceabilityMasterId,
    this.growerName,
    this.traceCode,
    this.notes,
    this.growerId,
    this.farmId,
    this.cropId,
    this.latitude,
    this.longitude,
    this.geoLocation,
    this.photoUrl,
    this.photoPath,
    this.activities = const [],
  });

  final String eventTypeId;
  final String eventCode;
  final String eventDate;
  final String? traceabilityMasterId;
  final String? growerName;
  final String? traceCode;
  final String? notes;
  final String? growerId;
  final String? farmId;
  final String? cropId;
  final double? latitude;
  final double? longitude;
  final String? geoLocation;
  final String? photoUrl;
  final String? photoPath;
  final List<StockSubmissionActivityDraft> activities;
  final Map<int, Map<String, dynamic>> formDataByNo;
}

class StockSubmissionActivityDraft {
  const StockSubmissionActivityDraft({
    required this.activityIds,
    required this.operationMethodIds,
    this.activityDate,
    this.labourersCount,
    this.professionalId,
    this.professionalName,
  });

  final List<String> activityIds;
  final List<String> operationMethodIds;
  final String? activityDate;
  final int? labourersCount;
  final String? professionalId;
  final String? professionalName;

  Map<String, dynamic> toPayload() {
    return {
      'activityIds': activityIds,
      'operationMethodIds': operationMethodIds,
      'activityDate': activityDate,
      'labourersCount': labourersCount,
      'professionalId': professionalId,
      'professionalName': professionalName,
    }..removeWhere((key, value) => value == null);
  }
}

dynamic _decodeJson(Object? value) {
  if (value == null) return null;
  if (value is! String || value.isEmpty) return null;
  try {
    return jsonDecode(value);
  } catch (_) {
    return null;
  }
}

int _parseInt(Object? value, {required int fallback}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

bool _parseBool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    return normalized == 'true' || normalized == '1' || normalized == 'yes';
  }
  return false;
}

String _normalizeFieldType(Object? value) {
  final type = value?.toString().trim().toLowerCase() ?? 'text';
  switch (type) {
    case 'dropdown':
    case 'select':
    case 'choice':
      return 'select';
    case 'bool':
    case 'boolean':
    case 'checkbox':
      return 'boolean';
    case 'decimal':
    case 'integer':
    case 'numeric':
      return 'number';
    case 'multiline':
    case 'longtext':
      return 'textarea';
    default:
      return type.isEmpty ? 'text' : type;
  }
}

dynamic _normalizeOptions(Object? value) {
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    try {
      return jsonDecode(trimmed);
    } catch (_) {
      return trimmed
          .split(',')
          .map((option) => option.trim())
          .where((option) => option.isNotEmpty)
          .toList();
    }
  }
  return value;
}
