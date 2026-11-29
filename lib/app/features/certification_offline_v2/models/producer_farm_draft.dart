import 'package:copramis_tool/app/core/services/file/file_upload_service.dart';

/// A locally captured v2 farm. The map matches `ProducerPatch.farms` on sync.
class ProducerFarmDraft {
  const ProducerFarmDraft({
    required this.name,
    required this.wardId,
    required this.areaValue,
    required this.areaUnit,
    required this.landTenureCode,
    required this.cropIds,
    this.locationIds = const {},
    this.villageId,
    this.cultivatedAreaValue,
    this.landTenureOther,
    this.farmingPractice,
    this.boundaryPoints = const [],
    this.boundaryCaptureMethod,
    this.surveyDocument,
    this.farmPhoto,
  });

  final String name;
  final String wardId;
  final String? villageId;
  final double areaValue;
  final String areaUnit;
  final double? cultivatedAreaValue;
  final String landTenureCode;
  final String? landTenureOther;
  final String? farmingPractice;
  final List<String> cropIds;
  final Map<String, dynamic> locationIds;
  final List<Map<String, double>> boundaryPoints;
  final String? boundaryCaptureMethod;
  final FileUploadResult? surveyDocument;
  final FileUploadResult? farmPhoto;

  Map<String, dynamic> toPayload() => {
    'changeAction': 'ADD',
    'includeInRegistration': true,
    if (name.trim().isNotEmpty) 'farmName': name.trim(),
    'location': {
      ...locationIds,
      'wardId': wardId,
      if (villageId != null) 'villageId': villageId,
      if (boundaryPoints.isNotEmpty)
        'boundaryGeoJson': {
          'type': 'Polygon',
          'coordinates': [
            [
              ...boundaryPoints.map(
                (point) => [point['longitude'], point['latitude']],
              ),
              [
                boundaryPoints.first['longitude'],
                boundaryPoints.first['latitude'],
              ],
            ],
          ],
        },
    },
    if (boundaryPoints.isNotEmpty && boundaryCaptureMethod != null)
      'boundaryCaptureMethod': boundaryCaptureMethod,
    if (surveyDocument != null)
      'surveyDocument': {
        'documentName': surveyDocument!.fileName,
        'documentMimeType': surveyDocument!.mimeType,
        'documentBase64': surveyDocument!.base64String,
      },
    if (farmPhoto != null)
      'farmPhoto': {
        'documentName': farmPhoto!.fileName,
        'documentMimeType': farmPhoto!.mimeType,
        'documentBase64': farmPhoto!.base64String,
      },
    'landTenureCode': landTenureCode,
    if (landTenureCode == 'OTHER' && landTenureOther != null)
      'landTenureOther': landTenureOther,
    'areaValue': areaValue,
    'areaUnit': areaUnit,
    if (cultivatedAreaValue != null) 'cultivatedAreaValue': cultivatedAreaValue,
    if (farmingPractice != null) 'farmingPractice': farmingPractice,
    'crops': [
      for (final cropId in cropIds) {'cropId': cropId, 'changeAction': 'ADD'},
    ],
  };
}
