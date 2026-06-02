import 'dart:convert';
import 'package:json_annotation/json_annotation.dart';
part 'service_model.g.dart';

@JsonSerializable()
class ServiceModel {
  @JsonKey(name: 'id')
  final String serverId;
  final String name;
  final String? description;
  final bool active;
  final DateTime? lastModified;
  final String? serviceCode;
  final String? category;

  const ServiceModel({
    required this.serverId,
    required this.name,
    this.description,
    this.active = true,
    this.lastModified,
    this.serviceCode,
    this.category,
  });

  factory ServiceModel.fromJson(Map<String, dynamic> json) =>
      _$ServiceModelFromJson(json);
  Map<String, dynamic> toJson() => _$ServiceModelToJson(this);

  Map<String, dynamic> toDbMap() => {
    'server_id': serverId,
    'name': name,
    'description': description,
    'active': active ? 1 : 0,
    'service_code': serviceCode,
    'category': category,
    'last_modified': lastModified?.toIso8601String(),
  };

  factory ServiceModel.fromDbMap(Map<String, dynamic> map) => ServiceModel(
    serverId: map['server_id'] as String,
    name: map['name'] as String,
    description: map['description'] as String?,
    active: (map['active'] as int?) == 1,
    serviceCode: map['service_code'] as String?,
    category: map['category'] as String?,
    lastModified: map['last_modified'] != null
        ? DateTime.tryParse(map['last_modified'] as String)
        : null,
  );

  /// Grower profiling is the only offline flow that requires farm capture.
  bool get requiresFarmCapture {
    final normalizedCategory = category?.trim().toUpperCase();
    final normalizedCode = serviceCode?.trim().toUpperCase();
    final normalizedName = name.trim().toUpperCase();

    if (normalizedCode == 'GROWER' ||
        normalizedCode == 'GROWER_PROFILING' ||
        normalizedName.contains('GROWER')) {
      return true;
    }

    return normalizedCategory == 'GROWER';
  }

  bool get isPremiseProfiling {
    final normalizedCategory = category?.trim().toUpperCase();
    final normalizedCode = serviceCode?.trim().toUpperCase();
    final normalizedName = name.trim().toUpperCase();

    return normalizedCode == 'PREMISE' ||
        normalizedCode == 'PREMISE_PROFILING' ||
        normalizedCategory == 'PREMISE' ||
        normalizedName.contains('PREMISE');
  }

  String get registrationTarget {
    if (requiresFarmCapture) return 'Grower';
    if (isPremiseProfiling) return 'Premise';

    final cleanedName = name
        .replaceAll(RegExp('profiling', caseSensitive: false), '')
        .replaceAll(RegExp('registration', caseSensitive: false), '')
        .trim();

    return cleanedName.isEmpty ? 'Applicant' : cleanedName;
  }

  String get registrationTargetPlural {
    final target = registrationTarget;
    if (target.toLowerCase().endsWith('s')) return target;
    if (target.toLowerCase() == 'premise') return 'Premises';
    return '${target}s';
  }
}

@JsonSerializable()
class RequiredFieldModel {
  @JsonKey(name: 'id')
  final String serverId;
  final String name;
  final String? description;
  final bool required;
  final String fieldType;
  final String? fieldOptions;
  final String? validationRules;
  final String? placeholder;
  final String? defaultValue;
  final int displayOrder;

  const RequiredFieldModel({
    required this.serverId,
    required this.name,
    this.description,
    this.required = false,
    required this.fieldType,
    this.fieldOptions,
    this.validationRules,
    this.placeholder,
    this.defaultValue,
    this.displayOrder = 0,
  });

  factory RequiredFieldModel.fromJson(Map<String, dynamic> json) =>
      _$RequiredFieldModelFromJson(json);
  Map<String, dynamic> toJson() => _$RequiredFieldModelToJson(this);

  Map<String, dynamic> toDbMap(String serviceId) => {
    'server_id': serverId,
    'service_id': serviceId,
    'name': name,
    'description': description,
    'required': required ? 1 : 0,
    'field_type': fieldType,
    'field_options': fieldOptions,
    'validation_rules': validationRules,
    'placeholder': placeholder,
    'default_value': defaultValue,
    'display_order': displayOrder,
  };

  factory RequiredFieldModel.fromDbMap(Map<String, dynamic> map) =>
      RequiredFieldModel(
        serverId: map['server_id'] as String,
        name: map['name'] as String,
        description: map['description'] as String?,
        required: (map['required'] as int?) == 1,
        fieldType: map['field_type'] as String,
        fieldOptions: map['field_options'] as String?,
        validationRules: map['validation_rules'] as String?,
        placeholder: map['placeholder'] as String?,
        defaultValue: map['default_value'] as String?,
        displayOrder: map['display_order'] as int? ?? 0,
      );

  /// Parse field options for dropdowns
  List<String> get optionsList {
    if (fieldOptions == null || fieldOptions!.isEmpty) return [];
    return fieldOptions!.split(',').map((e) => e.trim()).toList();
  }

  /// Parse field options as {value, label} maps.
  /// Handles JSON array format: [{"value":"...","label":"..."}]
  /// Falls back to plain comma-separated values where value == label.
  List<Map<String, String>> get optionsMapList {
    if (fieldOptions == null || fieldOptions!.isEmpty) return [];
    try {
      final parsed = jsonDecode(fieldOptions!) as List<dynamic>;
      return parsed.map((e) {
        final map = e as Map<String, dynamic>;
        final value =
            map['value']?.toString() ?? map['label']?.toString() ?? '';
        final label =
            map['label']?.toString() ?? map['value']?.toString() ?? '';
        return {'value': value, 'label': label};
      }).toList();
    } catch (_) {
      return fieldOptions!.split(',').map((e) {
        final s = e.trim();
        return {'value': s, 'label': s};
      }).toList();
    }
  }
}

@JsonSerializable(createToJson: false)
class ServiceSyncResponse {
  final ServiceModel service;
  final List<RequiredFieldModel> requiredFields;
  final int totalFields;
  final DateTime? timestamp;
  final bool hasChanges;

  const ServiceSyncResponse({
    required this.service,
    this.requiredFields = const [],
    this.totalFields = 0,
    this.timestamp,
    this.hasChanges = false,
  });

  factory ServiceSyncResponse.fromJson(Map<String, dynamic> json) =>
      _$ServiceSyncResponseFromJson(json);
}
