// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'service_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ServiceModel _$ServiceModelFromJson(Map<String, dynamic> json) => ServiceModel(
  serverId: json['id'] as String,
  name: json['name'] as String,
  description: json['description'] as String?,
  active: json['active'] as bool? ?? true,
  lastModified: json['lastModified'] == null
      ? null
      : DateTime.parse(json['lastModified'] as String),
  serviceCode: json['serviceCode'] as String?,
  category: json['category'] as String?,
);

Map<String, dynamic> _$ServiceModelToJson(ServiceModel instance) =>
    <String, dynamic>{
      'id': instance.serverId,
      'name': instance.name,
      'description': instance.description,
      'active': instance.active,
      'lastModified': instance.lastModified?.toIso8601String(),
      'serviceCode': instance.serviceCode,
      'category': instance.category,
    };

RequiredFieldModel _$RequiredFieldModelFromJson(Map<String, dynamic> json) =>
    RequiredFieldModel(
      serverId: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      required: json['required'] as bool? ?? false,
      fieldType: json['fieldType'] as String,
      fieldOptions: json['fieldOptions'] as String?,
      validationRules: json['validationRules'] as String?,
      placeholder: json['placeholder'] as String?,
      defaultValue: json['defaultValue'] as String?,
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$RequiredFieldModelToJson(RequiredFieldModel instance) =>
    <String, dynamic>{
      'id': instance.serverId,
      'name': instance.name,
      'description': instance.description,
      'required': instance.required,
      'fieldType': instance.fieldType,
      'fieldOptions': instance.fieldOptions,
      'validationRules': instance.validationRules,
      'placeholder': instance.placeholder,
      'defaultValue': instance.defaultValue,
      'displayOrder': instance.displayOrder,
    };

ServiceSyncResponse _$ServiceSyncResponseFromJson(Map<String, dynamic> json) =>
    ServiceSyncResponse(
      service: ServiceModel.fromJson(json['service'] as Map<String, dynamic>),
      requiredFields:
          (json['requiredFields'] as List<dynamic>?)
              ?.map(
                (e) => RequiredFieldModel.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
      totalFields: (json['totalFields'] as num?)?.toInt() ?? 0,
      timestamp: json['timestamp'] == null
          ? null
          : DateTime.parse(json['timestamp'] as String),
      hasChanges: json['hasChanges'] as bool? ?? false,
    );
