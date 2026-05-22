// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'required_document_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RequiredDocumentModel _$RequiredDocumentModelFromJson(
  Map<String, dynamic> json,
) => RequiredDocumentModel(
  serverId: json['id'] as String,
  name: json['name'] as String,
  description: json['description'] as String?,
  required: json['required'] as bool? ?? false,
  validationRules: json['validationRules'] as String?,
  documentType: json['documentType'] as String,
  acceptedFormats: json['acceptedFormats'] as String?,
  maxFileSizeBytes: (json['maxFileSizeBytes'] as num?)?.toInt(),
);

Map<String, dynamic> _$RequiredDocumentModelToJson(
  RequiredDocumentModel instance,
) => <String, dynamic>{
  'id': instance.serverId,
  'name': instance.name,
  'description': instance.description,
  'required': instance.required,
  'validationRules': instance.validationRules,
  'documentType': instance.documentType,
  'acceptedFormats': instance.acceptedFormats,
  'maxFileSizeBytes': instance.maxFileSizeBytes,
};

DocumentSyncResponse _$DocumentSyncResponseFromJson(
  Map<String, dynamic> json,
) => DocumentSyncResponse(
  documents:
      (json['documents'] as List<dynamic>?)
          ?.map(
            (e) => RequiredDocumentModel.fromJson(e as Map<String, dynamic>),
          )
          .toList() ??
      const [],
  totalDocuments: (json['totalDocuments'] as num?)?.toInt() ?? 0,
  timestamp: json['timestamp'] == null
      ? null
      : DateTime.parse(json['timestamp'] as String),
  hasChanges: json['hasChanges'] as bool? ?? false,
);
