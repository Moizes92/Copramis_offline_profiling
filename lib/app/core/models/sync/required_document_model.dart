import 'package:json_annotation/json_annotation.dart';
part 'required_document_model.g.dart';

@JsonSerializable()
class RequiredDocumentModel {
  @JsonKey(name: 'id')
  final String serverId;
  final String name;
  final String? description;
  final bool required;
  final String? validationRules;
  final String documentType;
  final String? acceptedFormats;
  final int? maxFileSizeBytes;

  const RequiredDocumentModel({
    required this.serverId,
    required this.name,
    this.description,
    this.required = false,
    this.validationRules,
    required this.documentType,
    this.acceptedFormats,
    this.maxFileSizeBytes,
  });

  factory RequiredDocumentModel.fromJson(Map<String, dynamic> json) =>
      _$RequiredDocumentModelFromJson(json);
  Map<String, dynamic> toJson() => _$RequiredDocumentModelToJson(this);

  Map<String, dynamic> toDbMap() => {
    'server_id': serverId,
    'name': name,
    'description': description,
    'required': required ? 1 : 0,
    'validation_rules': validationRules,
    'document_type': documentType,
    'accepted_formats': acceptedFormats,
    'max_file_size_bytes': maxFileSizeBytes,
  };

  factory RequiredDocumentModel.fromDbMap(Map<String, dynamic> map) =>
      RequiredDocumentModel(
        serverId: map['server_id'] as String,
        name: map['name'] as String,
        description: map['description'] as String?,
        required: (map['required'] as int?) == 1,
        validationRules: map['validation_rules'] as String?,
        documentType: map['document_type'] as String,
        acceptedFormats: map['accepted_formats'] as String?,
        maxFileSizeBytes: map['max_file_size_bytes'] as int?,
      );

  /// Get list of accepted file extensions
  List<String> get formatsList {
    if (acceptedFormats == null || acceptedFormats!.isEmpty) return [];
    return acceptedFormats!
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .toList();
  }

  /// Max file size in MB for display
  String get maxFileSizeMb {
    if (maxFileSizeBytes == null) return 'No limit';
    return '${(maxFileSizeBytes! / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

@JsonSerializable(createToJson: false)
class DocumentSyncResponse {
  final List<RequiredDocumentModel> documents;
  final int totalDocuments;
  final DateTime? timestamp;
  final bool hasChanges;

  const DocumentSyncResponse({
    this.documents = const [],
    this.totalDocuments = 0,
    this.timestamp,
    this.hasChanges = false,
  });

  factory DocumentSyncResponse.fromJson(Map<String, dynamic> json) =>
      _$DocumentSyncResponseFromJson(json);
}
