import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:copramis_tool/app/core/config/environment_config.dart';
import '../../models/sync/push_sync_models.dart';
import '../../repositories/local/local_location_repository.dart';
import '../../utils/geojson_helper.dart';

/// Transforms local database records to API payload format
///
/// Handles conversion of offline registration data including:
/// - Profile information â†’ Applicant payload
/// - Farm data â†’ Farm payloads with location hierarchy
/// - Documents â†’ Base64 encoded document payloads
/// - Dynamic fields â†’ Service field payloads
class PayloadTransformer {
  final LocalLocationRepository _locationRepo;

  PayloadTransformer([LocalLocationRepository? locationRepo])
    : _locationRepo = locationRepo ?? LocalLocationRepository();

  /// Transform a complete registration record to API payload
  ///
  /// Takes a registration map (from getRegistrationWithDetails) and
  /// converts it to the [OfflineApplicationPayload] format expected by the API.
  Future<OfflineApplicationPayload> transformRegistration(
    Map<String, dynamic> registration,
  ) async {
    debugPrint(
      '[PayloadTransformer] ------------------------------------------',
    );
    debugPrint(
      '[PayloadTransformer] ðŸ”„ Transforming registration ID: ${registration['id']}',
    );

    // Build applicant payload
    final applicant = await _buildApplicantPayload(registration);
    debugPrint('[PayloadTransformer] âœ… Built applicant: ${applicant.name}');

    // Build application payload with farms and service fields
    final application = await _buildApplicationPayload(registration);
    debugPrint(
      '[PayloadTransformer] âœ… Built application with ${application.farms.length} farms',
    );

    final payload = OfflineApplicationPayload(
      offlineApplicationId: registration['id'] as int,
      applicant: applicant,
      application: application,
      submissionDate: registration['created_at'] as String?,
    );

    // Keep the payload shape visible without dumping encoded file content.
    debugPrint('[PayloadTransformer] ðŸ“¤ PAYLOAD JSON:');
    debugPrint(
      const JsonEncoder.withIndent(
        '  ',
      ).convert(_redactBase64(payload.toJson())),
    );

    return payload;
  }

  /// Build applicant payload from registration data
  Future<ApplicantPayload> _buildApplicantPayload(
    Map<String, dynamic> registration,
  ) async {
    // Concatenate name from first_name + last_name
    final firstName = registration['first_name'] as String? ?? '';
    final lastName = registration['last_name'] as String? ?? '';
    final fullName = '$firstName $lastName'.trim();

    // Build location hierarchy if village_id exists
    LocationHierarchyPayload? location;
    final villageId = registration['village_id'] as String?;
    if (villageId != null && villageId.isNotEmpty) {
      location = await _buildLocationHierarchy(villageId);
    }

    // Build documents list
    final docsData = registration['documents'] as List<dynamic>? ?? [];
    final documents = await _buildDocuments(docsData);

    return ApplicantPayload(
      entityType:
          registration['applicant_type'] as String? ?? EntityTypes.individual,
      name: fullName.isNotEmpty ? fullName : 'Unknown',
      businessName: registration['business_name'] as String?,
      phoneNumber: registration['phone_number'] as String?,
      idNumber: registration['id_number'] as String?,
      email: registration['email'] as String?,
      address: registration['address'] as String?,
      tinNumber:
          (registration['applicant_type'] as String? ?? '').toUpperCase() ==
              'COMPANY'
          ? registration['tin_number'] as String?
          : null,
      location: location,
      applicantDocuments: documents.isNotEmpty ? documents : null,
      staffRegistration: EnvironmentConfig.isPortalRealm ? null : true,
    );
  }

  /// Build application detail payload
  Future<ApplicationDetailPayload> _buildApplicationPayload(
    Map<String, dynamic> registration,
  ) async {
    // Build farms â€” pass registration for applicantId lookup
    final farmsData = registration['farms'] as List<dynamic>? ?? [];
    final farms = await _buildFarms(farmsData, registration);

    // Build service fields from dynamic fields
    final fieldsData = registration['dynamic_fields'] as List<dynamic>? ?? [];
    final serviceFields = _buildServiceFields(fieldsData);

    return ApplicationDetailPayload(
      farms: farms,
      serviceFields: serviceFields.isNotEmpty ? serviceFields : null,
      staffRegistration: EnvironmentConfig.isPortalRealm ? null : true,
    );
  }

  /// Build location hierarchy from village ID
  /// Traverses up the hierarchy to get region â†’ district â†’ council â†’ ward â†’ village
  Future<LocationHierarchyPayload> _buildLocationHierarchy(
    String villageId,
  ) async {
    debugPrint(
      '[PayloadTransformer] ðŸ“ Building location hierarchy for village: $villageId',
    );

    final village = await _locationRepo.getLocationById(villageId);
    if (village == null) {
      debugPrint('[PayloadTransformer] âš ï¸ Village not found: $villageId');
      return const LocationHierarchyPayload();
    }

    // Get the full hierarchy path
    final hierarchy = await _locationRepo.getHierarchyPath(villageId);

    LocationRefPayload? region;
    LocationRefPayload? district;
    LocationRefPayload? council;
    LocationRefPayload? ward;
    LocationRefPayload? villageRef;

    for (final loc in hierarchy) {
      final ref = LocationRefPayload(id: loc.serverId, name: loc.name);

      switch (loc.level.toUpperCase()) {
        case 'REGION':
          region = ref;
          break;
        case 'DISTRICT':
          district = ref;
          break;
        case 'COUNCIL':
          council = ref;
          break;
        case 'WARD':
          ward = ref;
          break;
        case 'VILLAGE':
          villageRef = ref;
          break;
      }
    }

    debugPrint('[PayloadTransformer] âœ… Location hierarchy built:');
    debugPrint('[PayloadTransformer]   Region: ${region?.name}');
    debugPrint('[PayloadTransformer]   District: ${district?.name}');
    debugPrint('[PayloadTransformer]   Council: ${council?.name}');
    debugPrint('[PayloadTransformer]   Ward: ${ward?.name}');
    debugPrint('[PayloadTransformer]   Village: ${villageRef?.name}');

    return LocationHierarchyPayload(
      region: region,
      district: district,
      council: council,
      ward: ward,
      village: villageRef,
    );
  }

  /// Build farm location hierarchy from village ID, including boundary GeoJSON
  Future<FarmLocationHierarchyPayload> _buildFarmLocationHierarchy(
    String villageId,
    Map<String, dynamic>? boundaryGeoJson,
  ) async {
    debugPrint(
      '[PayloadTransformer] ðŸ“ Building farm location hierarchy for village: $villageId',
    );

    final village = await _locationRepo.getLocationById(villageId);
    if (village == null) {
      debugPrint('[PayloadTransformer] âš ï¸ Village not found: $villageId');
      return FarmLocationHierarchyPayload(boundaryGeoJson: boundaryGeoJson);
    }

    final hierarchy = await _locationRepo.getHierarchyPath(villageId);

    LocationRefPayload? region;
    LocationRefPayload? district;
    LocationRefPayload? council;
    LocationRefPayload? ward;
    LocationRefPayload? villageRef;

    for (final loc in hierarchy) {
      final ref = LocationRefPayload(id: loc.serverId, name: loc.name);

      switch (loc.level.toUpperCase()) {
        case 'REGION':
          region = ref;
          break;
        case 'DISTRICT':
          district = ref;
          break;
        case 'COUNCIL':
          council = ref;
          break;
        case 'WARD':
          ward = ref;
          break;
        case 'VILLAGE':
          villageRef = ref;
          break;
      }
    }

    debugPrint('[PayloadTransformer] âœ… Farm location hierarchy built:');
    debugPrint('[PayloadTransformer]   Region: ${region?.name}');
    debugPrint('[PayloadTransformer]   District: ${district?.name}');
    debugPrint('[PayloadTransformer]   Council: ${council?.name}');
    debugPrint('[PayloadTransformer]   Ward: ${ward?.name}');
    debugPrint('[PayloadTransformer]   Village: ${villageRef?.name}');
    debugPrint(
      '[PayloadTransformer]   BoundaryGeoJson: ${boundaryGeoJson != null ? 'present' : 'null'}',
    );

    return FarmLocationHierarchyPayload(
      region: region,
      district: district,
      council: council,
      ward: ward,
      village: villageRef,
      boundaryGeoJson: boundaryGeoJson,
    );
  }

  /// Build farm payloads from farm data
  Future<List<FarmPayload>> _buildFarms(
    List<dynamic> farmsData,
    Map<String, dynamic> registration,
  ) async {
    if (farmsData.isEmpty) {
      // Non-grower services intentionally skip farm capture.
      return [];
    }

    // Grower's server_id â€” null on first push, backend accepts null
    final applicantServerId = registration['server_id'] as String?;

    final farms = <FarmPayload>[];
    for (final farmMap in farmsData) {
      final farm = farmMap as Map<String, dynamic>;

      // Build GeoJSON from boundary points
      final geojson = _buildGeoJson(farm['boundary_points']);

      // Build farm location hierarchy (includes boundaryGeoJson) if village_id exists
      FarmLocationHierarchyPayload? farmLocation;
      final farmVillageId = farm['village_id'] as String?;
      if (farmVillageId != null && farmVillageId.isNotEmpty) {
        farmLocation = await _buildFarmLocationHierarchy(
          farmVillageId,
          geojson,
        );
      } else if (geojson != null) {
        // No village but we have boundary â€” still include geo
        farmLocation = FarmLocationHierarchyPayload(boundaryGeoJson: geojson);
      }

      // Parse crops
      final crops = _parseCrops(farm['crops']);

      // Convert size unit to uppercase for API
      String sizeUnit = (farm['size_unit'] as String? ?? 'Acres').toUpperCase();
      if (sizeUnit == 'ACRE') sizeUnit = SizeUnits.acres;
      if (sizeUnit == 'HECTARE') sizeUnit = SizeUnits.hectares;

      farms.add(
        FarmPayload(
          id: farm['local_id'] as String?,
          farmName: farm['farm_name'] as String?,
          totalFarmSize: (farm['farm_size'] as num?)?.toDouble() ?? 0,
          sizeUnit: sizeUnit,
          cultivatedArea: (farm['cultivated_area'] as num?)?.toDouble(),
          landOwnership: farm['land_ownership'] as String?,
          currentLandUse: farm['current_land_use'] as String?,
          soilType: farm['soil_type'] as String?,
          farmingType: farm['farming_type'] as String?,
          soilTested: farm['soil_tested'] == 1,
          location: farmLocation,
          crops: crops,
          attachment: farm['attachment_path'] as String?,
          farmAttachmentType: farm['attachment_type'] as String?,
          applicantId: applicantServerId,
        ),
      );
    }

    return farms;
  }

  /// Build GeoJSON Polygon from boundary points data
  ///
  /// Converts stored boundary points to GeoJSON format with:
  /// - [longitude, latitude] coordinate order per RFC 7946
  /// - First coordinate duplicated as last to close polygon
  Map<String, dynamic>? _buildGeoJson(dynamic boundaryData) {
    if (boundaryData == null) return null;

    List<dynamic> points;
    if (boundaryData is String) {
      try {
        points = jsonDecode(boundaryData) as List<dynamic>;
      } catch (e) {
        debugPrint(
          '[PayloadTransformer] âš ï¸ Failed to parse boundary points: $e',
        );
        return null;
      }
    } else if (boundaryData is List) {
      points = boundaryData;
    } else {
      return null;
    }

    if (points.isEmpty) return null;

    // Convert to BoundaryPointData list
    final boundaryPoints = points.map((point) {
      final p = point as Map<String, dynamic>;
      return {
        'latitude':
            (p['latitude'] as num?)?.toDouble() ??
            (p['lat'] as num?)?.toDouble() ??
            0.0,
        'longitude':
            (p['longitude'] as num?)?.toDouble() ??
            (p['lng'] as num?)?.toDouble() ??
            (p['lon'] as num?)?.toDouble() ??
            0.0,
      };
    }).toList();

    // Use GeoJsonHelper to convert to proper GeoJSON format
    // This handles coordinate order and closing the polygon
    return GeoJsonHelper.toPolygonGeoJson(
      boundaryPoints.cast<Map<String, double>>(),
    );
  }

  /// Parse crops from JSON or string
  List<CropPayload>? _parseCrops(dynamic cropsData) {
    if (cropsData == null) return null;

    List<dynamic> crops;
    if (cropsData is String) {
      try {
        crops = jsonDecode(cropsData) as List<dynamic>;
      } catch (e) {
        debugPrint('[PayloadTransformer] âš ï¸ Failed to parse crops: $e');
        return null;
      }
    } else if (cropsData is List) {
      crops = cropsData;
    } else {
      return null;
    }

    if (crops.isEmpty) return null;

    return crops.map((crop) {
      final cropMap = crop as Map<String, dynamic>;
      return CropPayload(
        cropId: cropMap['crop_id'] as String?,
        cropName: cropMap['crop_name'] as String? ?? cropMap['name'] as String?,
        area: (cropMap['area'] as num?)?.toDouble(),
        areaUnit: cropMap['area_unit'] as String?,
      );
    }).toList();
  }

  /// Build document payloads with base64 encoding
  ///
  /// Handles two storage strategies:
  /// 1. [file_path] is a real file path â†’ read and encode the file bytes.
  /// 2. [file_path] holds pre-encoded base64 (stored at capture time) â†’
  ///    use the value directly. This is the strategy used for new offline
  ///    registrations where the temp-picker file may have been deleted.
  ///
  Future<List<DocumentPayload>> _buildDocuments(List<dynamic> docsData) async {
    final documents = <DocumentPayload>[];

    for (final docMap in docsData) {
      final doc = docMap as Map<String, dynamic>;

      String? fileContent;
      final filePath = doc['file_path'] as String?;
      if (filePath != null && filePath.isNotEmpty) {
        try {
          final file = File(filePath);
          if (await file.exists()) {
            // Strategy 1: read file bytes and encode
            final bytes = await file.readAsBytes();
            fileContent = base64Encode(bytes);
            debugPrint(
              '[PayloadTransformer] ðŸ“„ Encoded from file: ${doc['file_name']}',
            );
          } else {
            // Strategy 2: file_path already contains base64
            fileContent = filePath;
            debugPrint(
              '[PayloadTransformer] ðŸ“„ Using stored base64: ${doc['file_name']}',
            );
          }
        } catch (e) {
          // file_path is not a valid path â€” treat as base64 directly
          fileContent = filePath;
          debugPrint(
            '[PayloadTransformer] ðŸ“„ Using base64 (path error): ${doc['file_name']} â€” $e',
          );
        }
      }

      documents.add(
        DocumentPayload(
          requiredDocumentId: doc['document_type_id'] as String,
          fileName: doc['file_name'] as String,
          mimeType: doc['mime_type'] as String?,
          fileContent: fileContent,
          fileSize: doc['file_size'] as int?,
        ),
      );
    }

    return documents;
  }

  /// Build service field payloads from dynamic fields
  List<ServiceFieldPayload> _buildServiceFields(List<dynamic> fieldsData) {
    return fieldsData.map((fieldMap) {
      final field = fieldMap as Map<String, dynamic>;
      return ServiceFieldPayload(
        applicationServiceId: field['service_id'] as String?,
        requiredFieldId: field['field_id'] as String,
        value: _extractDynamicFieldValue(field['field_value'] as String?),
      );
    }).toList();
  }

  /// Extracts the API value from a stored field_value.
  /// File fields are stored as full JSON in the DB; extract just the base64.
  String? _extractDynamicFieldValue(String? raw) {
    if (raw == null || !raw.startsWith('{')) return raw;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map['base64'] as String? ?? raw;
    } catch (_) {
      return raw;
    }
  }

  dynamic _redactBase64(dynamic value) {
    if (value is List) {
      return value.map(_redactBase64).toList();
    }
    if (value is Map) {
      return value.map((key, item) {
        final normalizedKey = key.toString().toLowerCase();
        if (normalizedKey == 'filecontent' || normalizedKey == 'base64') {
          return MapEntry(key, _encodedValueSummary(item));
        }
        if (normalizedKey == 'submittedvalue' &&
            item is String &&
            _looksLikeEncodedFile(item)) {
          return MapEntry(key, _encodedValueSummary(item));
        }
        return MapEntry(key, _redactBase64(item));
      });
    }
    return value;
  }

  String _encodedValueSummary(dynamic value) {
    if (value is! String || value.isEmpty) return '[empty]';
    return '[base64 ${value.length} chars]';
  }

  bool _looksLikeEncodedFile(String value) {
    return value.length > 256 &&
        RegExp(r'^[A-Za-z0-9+/=\r\n]+$').hasMatch(value);
  }

  /// Transform multiple registrations in parallel for efficiency
  Future<List<OfflineApplicationPayload>> transformBatch(
    List<Map<String, dynamic>> registrations,
  ) async {
    debugPrint(
      '[PayloadTransformer] ==========================================',
    );
    debugPrint(
      '[PayloadTransformer] ðŸ“¦ Transforming batch of ${registrations.length} registrations',
    );

    final futures = registrations.map((reg) => transformRegistration(reg));
    final results = await Future.wait(futures);

    debugPrint('[PayloadTransformer] âœ… Batch transformation complete');
    debugPrint(
      '[PayloadTransformer] ==========================================',
    );

    return results;
  }
}


