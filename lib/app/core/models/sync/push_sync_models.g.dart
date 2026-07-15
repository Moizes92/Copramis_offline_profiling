// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'push_sync_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

OfflineApplicationPayload _$OfflineApplicationPayloadFromJson(
  Map<String, dynamic> json,
) => OfflineApplicationPayload(
  offlineApplicationId: (json['offlineApplicationId'] as num).toInt(),
  applicant: ApplicantPayload.fromJson(
    json['applicant'] as Map<String, dynamic>,
  ),
  application: ApplicationDetailPayload.fromJson(
    json['application'] as Map<String, dynamic>,
  ),
  submissionDate: json['submissionDate'] as String?,
);

Map<String, dynamic> _$OfflineApplicationPayloadToJson(
  OfflineApplicationPayload instance,
) => <String, dynamic>{
  'offlineApplicationId': instance.offlineApplicationId,
  'applicant': instance.applicant.toJson(),
  'application': instance.application.toJson(),
  'submissionDate': instance.submissionDate,
};

ApplicantPayload _$ApplicantPayloadFromJson(Map<String, dynamic> json) =>
    ApplicantPayload(
      entityType: json['entityType'] as String,
      name: json['name'] as String,
      businessName: json['businessName'] as String?,
      phoneNumber: json['businessPhoneNumber'] as String?,
      idNumber: json['idNumber'] as String?,
      email: json['businessEmail'] as String?,
      address: json['physicalAddress'] as String?,
      tinNumber: json['tinNumber'] as String?,
      location: json['location'] == null
          ? null
          : LocationHierarchyPayload.fromJson(
              json['location'] as Map<String, dynamic>,
            ),
      applicantDocuments: (json['applicantDocuments'] as List<dynamic>?)
          ?.map((e) => DocumentPayload.fromJson(e as Map<String, dynamic>))
          .toList(),
      staffRegistration: json['staffRegistration'] as bool?,
    );

Map<String, dynamic> _$ApplicantPayloadToJson(ApplicantPayload instance) =>
    <String, dynamic>{
      'entityType': instance.entityType,
      'name': instance.name,
      'businessName': instance.businessName,
      'businessPhoneNumber': instance.phoneNumber,
      'idNumber': instance.idNumber,
      'businessEmail': instance.email,
      'physicalAddress': instance.address,
      'tinNumber': ?instance.tinNumber,
      'location': instance.location?.toJson(),
      'applicantDocuments': instance.applicantDocuments
          ?.map((e) => e.toJson())
          .toList(),
      if (instance.staffRegistration case final value?) 'staffRegistration': value,
    };

LocationHierarchyPayload _$LocationHierarchyPayloadFromJson(
  Map<String, dynamic> json,
) => LocationHierarchyPayload(
  region: json['region'] == null
      ? null
      : LocationRefPayload.fromJson(json['region'] as Map<String, dynamic>),
  district: json['district'] == null
      ? null
      : LocationRefPayload.fromJson(json['district'] as Map<String, dynamic>),
  council: json['council'] == null
      ? null
      : LocationRefPayload.fromJson(json['council'] as Map<String, dynamic>),
  ward: json['ward'] == null
      ? null
      : LocationRefPayload.fromJson(json['ward'] as Map<String, dynamic>),
  village: json['village'] == null
      ? null
      : LocationRefPayload.fromJson(json['village'] as Map<String, dynamic>),
);

Map<String, dynamic> _$LocationHierarchyPayloadToJson(
  LocationHierarchyPayload instance,
) => <String, dynamic>{
  'region': instance.region?.toJson(),
  'district': instance.district?.toJson(),
  'council': instance.council?.toJson(),
  'ward': instance.ward?.toJson(),
  'village': instance.village?.toJson(),
};

LocationRefPayload _$LocationRefPayloadFromJson(Map<String, dynamic> json) =>
    LocationRefPayload(id: json['id'] as String, name: json['name'] as String);

Map<String, dynamic> _$LocationRefPayloadToJson(LocationRefPayload instance) =>
    <String, dynamic>{'id': instance.id, 'name': instance.name};

FarmLocationHierarchyPayload _$FarmLocationHierarchyPayloadFromJson(
  Map<String, dynamic> json,
) => FarmLocationHierarchyPayload(
  region: json['region'] == null
      ? null
      : LocationRefPayload.fromJson(json['region'] as Map<String, dynamic>),
  district: json['district'] == null
      ? null
      : LocationRefPayload.fromJson(json['district'] as Map<String, dynamic>),
  council: json['council'] == null
      ? null
      : LocationRefPayload.fromJson(json['council'] as Map<String, dynamic>),
  ward: json['ward'] == null
      ? null
      : LocationRefPayload.fromJson(json['ward'] as Map<String, dynamic>),
  village: json['village'] == null
      ? null
      : LocationRefPayload.fromJson(json['village'] as Map<String, dynamic>),
  boundaryGeoJson: json['boundaryGeoJson'] as Map<String, dynamic>?,
);

Map<String, dynamic> _$FarmLocationHierarchyPayloadToJson(
  FarmLocationHierarchyPayload instance,
) => <String, dynamic>{
  'region': instance.region?.toJson(),
  'district': instance.district?.toJson(),
  'council': instance.council?.toJson(),
  'ward': instance.ward?.toJson(),
  'village': instance.village?.toJson(),
  'boundaryGeoJson': instance.boundaryGeoJson,
};

DocumentPayload _$DocumentPayloadFromJson(Map<String, dynamic> json) =>
    DocumentPayload(
      requiredDocumentId: json['requiredDocumentId'] as String,
      fileContent: json['fileContentBase64'] as String?,
      fileName: json['fileName'] as String,
      mimeType: json['contentType'] as String?,
      fileSize: (json['fileSize'] as num?)?.toInt(),
    );

Map<String, dynamic> _$DocumentPayloadToJson(DocumentPayload instance) =>
    <String, dynamic>{
      'requiredDocumentId': instance.requiredDocumentId,
      'fileContentBase64': instance.fileContent,
      'fileName': instance.fileName,
      'contentType': instance.mimeType,
      'fileSize': instance.fileSize,
    };

ApplicationDetailPayload _$ApplicationDetailPayloadFromJson(
  Map<String, dynamic> json,
) => ApplicationDetailPayload(
  serviceFields: (json['serviceFields'] as List<dynamic>?)
      ?.map((e) => ServiceFieldPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  farms: (json['farms'] as List<dynamic>)
      .map((e) => FarmPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  staffRegistration: json['staffRegistration'] as bool?,
);

Map<String, dynamic> _$ApplicationDetailPayloadToJson(
  ApplicationDetailPayload instance,
) => <String, dynamic>{
  'serviceFields': instance.serviceFields?.map((e) => e.toJson()).toList(),
  'farms': instance.farms.map((e) => e.toJson()).toList(),
  if (instance.staffRegistration case final value?) 'staffRegistration': value,
};

ServiceFieldPayload _$ServiceFieldPayloadFromJson(Map<String, dynamic> json) =>
    ServiceFieldPayload(
      applicationServiceId: json['applicationServiceId'] as String?,
      requiredFieldId: json['requiredFieldsId'] as String,
      value: json['submittedValue'] as String?,
    );

Map<String, dynamic> _$ServiceFieldPayloadToJson(
  ServiceFieldPayload instance,
) => <String, dynamic>{
  'applicationServiceId': instance.applicationServiceId,
  'requiredFieldsId': instance.requiredFieldId,
  'submittedValue': instance.value,
};

FarmPayload _$FarmPayloadFromJson(Map<String, dynamic> json) => FarmPayload(
  id: json['id'] as String?,
  farmName: json['farmName'] as String?,
  totalFarmSize: (json['totalFarmSize'] as num).toDouble(),
  sizeUnit: json['sizeUnit'] as String,
  cultivatedArea: (json['cultivatedArea'] as num?)?.toDouble(),
  landOwnership: json['landOwnership'] as String?,
  currentLandUse: json['currentLandUse'] as String?,
  soilType: json['soilType'] as String?,
  farmingType: json['farmingType'] as String?,
  soilTested: json['soilTested'] as bool?,
  location: json['location'] == null
      ? null
      : FarmLocationHierarchyPayload.fromJson(
          json['location'] as Map<String, dynamic>,
        ),
  crops: (json['crops'] as List<dynamic>?)
      ?.map((e) => CropPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  attachment: json['farmAttachment'] as String?,
  farmAttachmentType: json['farmAttachmentType'] as String?,
  applicantId: json['applicantId'] as String?,
);

Map<String, dynamic> _$FarmPayloadToJson(FarmPayload instance) =>
    <String, dynamic>{
      'id': instance.id,
      'farmName': instance.farmName,
      'totalFarmSize': instance.totalFarmSize,
      'sizeUnit': instance.sizeUnit,
      'cultivatedArea': instance.cultivatedArea,
      'landOwnership': instance.landOwnership,
      'currentLandUse': instance.currentLandUse,
      'soilType': instance.soilType,
      'farmingType': instance.farmingType,
      'soilTested': instance.soilTested,
      'location': instance.location?.toJson(),
      'crops': instance.crops?.map((e) => e.toJson()).toList(),
      'farmAttachment': instance.attachment,
      'farmAttachmentType': instance.farmAttachmentType,
      'applicantId': instance.applicantId,
    };

CropPayload _$CropPayloadFromJson(Map<String, dynamic> json) => CropPayload(
  cropId: json['cropId'] as String?,
  cropName: json['cropName'] as String?,
  area: (json['area'] as num?)?.toDouble(),
  areaUnit: json['areaUnit'] as String?,
);

Map<String, dynamic> _$CropPayloadToJson(CropPayload instance) =>
    <String, dynamic>{
      'cropId': instance.cropId,
      'cropName': instance.cropName,
      'area': instance.area,
      'areaUnit': instance.areaUnit,
    };

PushSyncResponse _$PushSyncResponseFromJson(Map<String, dynamic> json) =>
    PushSyncResponse(
      sessionId: json['sessionId'] as String,
      status: json['status'] as String?,
      message: json['message'] as String?,
      totalReceived: (json['totalReceived'] as num?)?.toInt(),
      timestamp: json['timestamp'] as String?,
    );

Map<String, dynamic> _$PushSyncResponseToJson(PushSyncResponse instance) =>
    <String, dynamic>{
      'sessionId': instance.sessionId,
      'status': instance.status,
      'message': instance.message,
      'totalReceived': instance.totalReceived,
      'timestamp': instance.timestamp,
    };

PushStatusResponse _$PushStatusResponseFromJson(Map<String, dynamic> json) =>
    PushStatusResponse(
      sessionId: json['sessionId'] as String,
      status: json['status'] as String,
      message: json['message'] as String?,
      startTime: json['startTime'] as String?,
      endTime: json['endTime'] as String?,
      totalReceived: (json['totalReceived'] as num?)?.toInt(),
      serverSuccessCount: (json['successCount'] as num?)?.toInt(),
      serverErrorCount: (json['errorCount'] as num?)?.toInt(),
      successfulUploads: (json['successfulUploads'] as List<dynamic>?)
          ?.map((e) => SuccessfulUpload.fromJson(e as Map<String, dynamic>))
          .toList(),
      failedUploads: (json['failedUploads'] as List<dynamic>?)
          ?.map((e) => FailedUpload.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$PushStatusResponseToJson(PushStatusResponse instance) =>
    <String, dynamic>{
      'sessionId': instance.sessionId,
      'status': instance.status,
      'message': instance.message,
      'startTime': instance.startTime,
      'endTime': instance.endTime,
      'totalReceived': instance.totalReceived,
      'successCount': instance.serverSuccessCount,
      'errorCount': instance.serverErrorCount,
      'successfulUploads': instance.successfulUploads
          ?.map((e) => e.toJson())
          .toList(),
      'failedUploads': instance.failedUploads?.map((e) => e.toJson()).toList(),
    };

SuccessfulUpload _$SuccessfulUploadFromJson(Map<String, dynamic> json) =>
    SuccessfulUpload(
      offlineApplicationId: (json['offlineApplicationId'] as num).toInt(),
      applicantId: json['applicantId'] as String?,
      serverId: json['applicationId'] as String?,
      applicationNumber: json['applicationNumber'] as String?,
      status: json['status'] as String?,
      message: json['message'] as String?,
    );

Map<String, dynamic> _$SuccessfulUploadToJson(SuccessfulUpload instance) =>
    <String, dynamic>{
      'offlineApplicationId': instance.offlineApplicationId,
      'applicantId': instance.applicantId,
      'applicationId': instance.serverId,
      'applicationNumber': instance.applicationNumber,
      'status': instance.status,
      'message': instance.message,
    };

FailedUpload _$FailedUploadFromJson(Map<String, dynamic> json) => FailedUpload(
  offlineApplicationId: (json['offlineApplicationId'] as num).toInt(),
  errorCode: json['errorCode'] as String?,
  errorMessage: json['errorMessage'] as String?,
  field: json['field'] as String?,
);

Map<String, dynamic> _$FailedUploadToJson(FailedUpload instance) =>
    <String, dynamic>{
      'offlineApplicationId': instance.offlineApplicationId,
      'errorCode': instance.errorCode,
      'errorMessage': instance.errorMessage,
      'field': instance.field,
    };

