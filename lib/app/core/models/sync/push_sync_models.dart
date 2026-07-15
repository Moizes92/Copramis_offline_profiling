import 'package:json_annotation/json_annotation.dart';
part 'push_sync_models.g.dart';

/// ============================================
/// PUSH SYNC MODELS
/// Models for uploading offline registrations to server
/// ============================================

// ---------------------------------------------
// REQUEST PAYLOADS
// ---------------------------------------------

/// Complete offline application payload for upload
@JsonSerializable(explicitToJson: true)
class OfflineApplicationPayload {
  /// Local database ID for tracking (used as offlineApplicationId)
  final int offlineApplicationId;

  /// Applicant information
  final ApplicantPayload applicant;

  /// Application details with farms and service fields
  final ApplicationDetailPayload application;

  /// Date the registration was captured offline (ISO 8601)
  final String? submissionDate;

  const OfflineApplicationPayload({
    required this.offlineApplicationId,
    required this.applicant,
    required this.application,
    this.submissionDate,
  });

  factory OfflineApplicationPayload.fromJson(Map<String, dynamic> json) =>
      _$OfflineApplicationPayloadFromJson(json);

  Map<String, dynamic> toJson() => _$OfflineApplicationPayloadToJson(this);
}

/// Applicant information for upload
@JsonSerializable(explicitToJson: true)
class ApplicantPayload {
  /// Entity type: INDIVIDUAL or COMPANY
  final String entityType;

  /// Full name (concatenated first + last name)
  final String name;

  /// Business name
  final String? businessName;

  /// Phone number
  @JsonKey(name: 'businessPhoneNumber')
  final String? phoneNumber;

  /// National ID or document number
  final String? idNumber;

  /// Email address
  @JsonKey(name: 'businessEmail')
  final String? email;

  /// Physical address
  @JsonKey(name: 'physicalAddress')
  final String? address;

  /// TIN number (required for COMPANY entity type, omitted for INDIVIDUAL)
  @JsonKey(name: 'tinNumber', includeIfNull: false)
  final String? tinNumber;

  /// Location hierarchy for applicant
  final LocationHierarchyPayload? location;

  /// Uploaded documents
  final List<DocumentPayload>? applicantDocuments;

  /// Marks records created by staff/BBT users.
  @JsonKey(includeIfNull: false)
  final bool? staffRegistration;

  const ApplicantPayload({
    required this.entityType,
    required this.name,
    this.businessName,
    this.phoneNumber,
    this.idNumber,
    this.email,
    this.address,
    this.tinNumber,
    this.location,
    this.applicantDocuments,
    this.staffRegistration,
  });

  factory ApplicantPayload.fromJson(Map<String, dynamic> json) =>
      _$ApplicantPayloadFromJson(json);

  Map<String, dynamic> toJson() => _$ApplicantPayloadToJson(this);
}

/// Location hierarchy for API
@JsonSerializable(explicitToJson: true)
class LocationHierarchyPayload {
  final LocationRefPayload? region;
  final LocationRefPayload? district;
  final LocationRefPayload? council;
  final LocationRefPayload? ward;
  final LocationRefPayload? village;

  const LocationHierarchyPayload({
    this.region,
    this.district,
    this.council,
    this.ward,
    this.village,
  });

  factory LocationHierarchyPayload.fromJson(Map<String, dynamic> json) =>
      _$LocationHierarchyPayloadFromJson(json);

  Map<String, dynamic> toJson() => _$LocationHierarchyPayloadToJson(this);
}

/// Location reference with ID and name
@JsonSerializable()
class LocationRefPayload {
  final String id;
  final String name;

  const LocationRefPayload({required this.id, required this.name});

  factory LocationRefPayload.fromJson(Map<String, dynamic> json) =>
      _$LocationRefPayloadFromJson(json);

  Map<String, dynamic> toJson() => _$LocationRefPayloadToJson(this);
}

/// Farm location hierarchy â€” same as LocationHierarchyPayload but includes
/// the farm boundary as a GeoJSON Polygon in [boundaryGeoJson].
@JsonSerializable(explicitToJson: true)
class FarmLocationHierarchyPayload {
  final LocationRefPayload? region;
  final LocationRefPayload? district;
  final LocationRefPayload? council;
  final LocationRefPayload? ward;
  final LocationRefPayload? village;

  /// GeoJSON Polygon describing the farm boundary
  final Map<String, dynamic>? boundaryGeoJson;

  const FarmLocationHierarchyPayload({
    this.region,
    this.district,
    this.council,
    this.ward,
    this.village,
    this.boundaryGeoJson,
  });

  factory FarmLocationHierarchyPayload.fromJson(Map<String, dynamic> json) =>
      _$FarmLocationHierarchyPayloadFromJson(json);

  Map<String, dynamic> toJson() => _$FarmLocationHierarchyPayloadToJson(this);
}

/// Document upload payload
@JsonSerializable()
class DocumentPayload {
  /// Required document ID from server
  final String requiredDocumentId;

  /// Base64 encoded file content
  @JsonKey(name: 'fileContentBase64')
  final String? fileContent;

  /// Original file name
  final String fileName;

  /// MIME type
  @JsonKey(name: 'contentType')
  final String? mimeType;

  /// File size in bytes
  final int? fileSize;

  const DocumentPayload({
    required this.requiredDocumentId,
    this.fileContent,
    required this.fileName,
    this.mimeType,
    this.fileSize,
  });

  factory DocumentPayload.fromJson(Map<String, dynamic> json) =>
      _$DocumentPayloadFromJson(json);

  Map<String, dynamic> toJson() => _$DocumentPayloadToJson(this);
}

/// Application detail payload
@JsonSerializable(explicitToJson: true)
class ApplicationDetailPayload {
  /// Dynamic service fields
  final List<ServiceFieldPayload>? serviceFields;

  /// Farm information
  final List<FarmPayload> farms;

  /// Marks applications created by staff/BBT users.
  @JsonKey(includeIfNull: false)
  final bool? staffRegistration;

  const ApplicationDetailPayload({
    this.serviceFields,
    required this.farms,
    this.staffRegistration,
  });

  factory ApplicationDetailPayload.fromJson(Map<String, dynamic> json) =>
      _$ApplicationDetailPayloadFromJson(json);

  Map<String, dynamic> toJson() => _$ApplicationDetailPayloadToJson(this);
}

/// Dynamic service field value
@JsonSerializable()
class ServiceFieldPayload {
  /// Service ID this field belongs to
  final String? applicationServiceId;

  /// Field ID from server
  @JsonKey(name: 'requiredFieldsId')
  final String requiredFieldId;

  /// Submitted field value
  @JsonKey(name: 'submittedValue')
  final String? value;

  const ServiceFieldPayload({
    this.applicationServiceId,
    required this.requiredFieldId,
    this.value,
  });

  factory ServiceFieldPayload.fromJson(Map<String, dynamic> json) =>
      _$ServiceFieldPayloadFromJson(json);

  Map<String, dynamic> toJson() => _$ServiceFieldPayloadToJson(this);
}

/// Farm information payload
@JsonSerializable(explicitToJson: true)
class FarmPayload {
  /// Offline-generated farm UUID
  final String? id;

  /// Farm name/identifier
  final String? farmName;

  /// Total farm size
  final double totalFarmSize;

  /// Size unit: ACRES or HECTARES
  final String sizeUnit;

  /// Cultivated area
  final double? cultivatedArea;

  /// Land ownership type
  final String? landOwnership;

  /// Current land use
  final String? currentLandUse;

  /// Soil type
  final String? soilType;

  /// Farming type (organic, conventional, etc.)
  final String? farmingType;

  /// Whether soil has been tested
  final bool? soilTested;

  /// Farm location hierarchy (includes boundaryGeoJson)
  final FarmLocationHierarchyPayload? location;

  /// Crops grown on this farm
  final List<CropPayload>? crops;

  /// Farm document/attachment (base64)
  @JsonKey(name: 'farmAttachment')
  final String? attachment;

  /// Farm attachment MIME type
  final String? farmAttachmentType;

  /// Applicant (grower) server ID
  final String? applicantId;

  const FarmPayload({
    this.id,
    this.farmName,
    required this.totalFarmSize,
    required this.sizeUnit,
    this.cultivatedArea,
    this.landOwnership,
    this.currentLandUse,
    this.soilType,
    this.farmingType,
    this.soilTested,
    this.location,
    this.crops,
    this.attachment,
    this.farmAttachmentType,
    this.applicantId,
  });

  factory FarmPayload.fromJson(Map<String, dynamic> json) =>
      _$FarmPayloadFromJson(json);

  Map<String, dynamic> toJson() => _$FarmPayloadToJson(this);
}

/// Crop information payload
@JsonSerializable()
class CropPayload {
  /// Crop ID from server
  final String? cropId;

  /// Crop name
  final String? cropName;

  /// Area dedicated to this crop
  final double? area;

  /// Unit for area
  final String? areaUnit;

  const CropPayload({this.cropId, this.cropName, this.area, this.areaUnit});

  factory CropPayload.fromJson(Map<String, dynamic> json) =>
      _$CropPayloadFromJson(json);

  Map<String, dynamic> toJson() => _$CropPayloadToJson(this);
}

// ---------------------------------------------
// RESPONSE MODELS
// ---------------------------------------------

/// Immediate response from batch upload
@JsonSerializable()
class PushSyncResponse {
  /// Session ID for polling status
  final String sessionId;

  /// Upload status: PROCESSING, COMPLETED, PARTIAL_SUCCESS, FAILED
  final String? status;

  /// Message from server
  final String? message;

  /// Total records received by server
  final int? totalReceived;

  /// Server-side timestamp
  final String? timestamp;

  const PushSyncResponse({
    required this.sessionId,
    this.status,
    this.message,
    this.totalReceived,
    this.timestamp,
  });

  factory PushSyncResponse.fromJson(Map<String, dynamic> json) =>
      _$PushSyncResponseFromJson(json);

  Map<String, dynamic> toJson() => _$PushSyncResponseToJson(this);
}

/// Status response from polling endpoint
@JsonSerializable(explicitToJson: true)
class PushStatusResponse {
  /// Session ID
  final String sessionId;

  /// Overall status: PROCESSING, COMPLETED, PARTIAL_SUCCESS, FAILED
  final String status;

  /// Message from server
  final String? message;

  /// Processing start time ISO 8601
  final String? startTime;

  /// Processing end time ISO 8601
  final String? endTime;

  /// Total records received
  final int? totalReceived;

  /// Server-reported success count
  @JsonKey(name: 'successCount')
  final int? serverSuccessCount;

  /// Server-reported error count
  @JsonKey(name: 'errorCount')
  final int? serverErrorCount;

  /// Successfully uploaded applications
  final List<SuccessfulUpload>? successfulUploads;

  /// Failed uploads with error details
  final List<FailedUpload>? failedUploads;

  const PushStatusResponse({
    required this.sessionId,
    required this.status,
    this.message,
    this.startTime,
    this.endTime,
    this.totalReceived,
    this.serverSuccessCount,
    this.serverErrorCount,
    this.successfulUploads,
    this.failedUploads,
  });

  factory PushStatusResponse.fromJson(Map<String, dynamic> json) =>
      _$PushStatusResponseFromJson(json);

  Map<String, dynamic> toJson() => _$PushStatusResponseToJson(this);

  /// Check if processing is complete
  bool get isComplete =>
      status == PushSyncStatus.completed ||
      status == PushSyncStatus.partialSuccess ||
      status == PushSyncStatus.failed;

  /// Check if all uploads succeeded
  bool get isFullSuccess => status == PushSyncStatus.completed;

  /// Get count of successful uploads
  int get successCount => successfulUploads?.length ?? 0;

  /// Get count of failed uploads
  int get failedCount => failedUploads?.length ?? 0;
}

/// Successful upload record
@JsonSerializable()
class SuccessfulUpload {
  /// Local application ID that was sent
  final int offlineApplicationId;

  /// Server-assigned applicant ID
  final String? applicantId;

  /// Server-assigned application ID
  @JsonKey(name: 'applicationId')
  final String? serverId;

  /// Server-assigned application number
  final String? applicationNumber;

  /// Upload status
  final String? status;

  /// Message from server
  final String? message;

  const SuccessfulUpload({
    required this.offlineApplicationId,
    this.applicantId,
    this.serverId,
    this.applicationNumber,
    this.status,
    this.message,
  });

  factory SuccessfulUpload.fromJson(Map<String, dynamic> json) =>
      _$SuccessfulUploadFromJson(json);

  Map<String, dynamic> toJson() => _$SuccessfulUploadToJson(this);
}

/// Failed upload with error details
@JsonSerializable()
class FailedUpload {
  /// Local application ID that failed
  final int offlineApplicationId;

  /// Error code from server
  final String? errorCode;

  /// Error message describing the failure
  final String? errorMessage;

  /// Field that caused the error (optional)
  final String? field;

  const FailedUpload({
    required this.offlineApplicationId,
    this.errorCode,
    this.errorMessage,
    this.field,
  });

  factory FailedUpload.fromJson(Map<String, dynamic> json) =>
      _$FailedUploadFromJson(json);

  Map<String, dynamic> toJson() => _$FailedUploadToJson(this);
}

// ---------------------------------------------
// CONSTANTS
// ---------------------------------------------

/// Push sync status values
class PushSyncStatus {
  static const processing = 'PROCESSING';
  static const completed = 'COMPLETED';
  static const partialSuccess = 'PARTIAL_SUCCESS';
  static const failed = 'FAILED';
}

/// Entity type values
class EntityTypes {
  static const individual = 'INDIVIDUAL';
  static const company = 'COMPANY';
}

/// Size unit values
class SizeUnits {
  static const acres = 'ACRES';
  static const hectares = 'HECTARES';
}


