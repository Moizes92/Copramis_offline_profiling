import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/sync_providers.dart';
import '../../../../core/repositories/local/local_registration_repository.dart';
import '../../../dashboard/providers/dashboard_providers.dart';
import '../registration_data_providers.dart';
import '../../views/widgets/saved_farm_model.dart';
import '../../views/widgets/crops_selection_field.dart';
import '../../views/widgets/farm_boundary_card.dart';
import 'profile_data_notifier.dart';
import 'farm_data_notifier.dart';
import 'details_data_notifier.dart';
import 'saved_farms_notifier.dart';

/// Provider for the local registration repository
final localRegistrationRepositoryProvider =
    Provider<LocalRegistrationRepository>((ref) {
      return LocalRegistrationRepository();
    });

/// Provider for dynamic service field values across registration steps.
///
/// Key   = required_field server_id
/// Value = field value (String, bool, etc.)
class SavedDynamicFieldsNotifier extends Notifier<Map<String, dynamic>> {
  @override
  Map<String, dynamic> build() => {};

  void setFields(Map<String, dynamic> fields) => state = fields;
  void clear() => state = {};
}

final savedDynamicFieldsProvider =
    NotifierProvider<SavedDynamicFieldsNotifier, Map<String, dynamic>>(
      SavedDynamicFieldsNotifier.new,
    );

/// Provider for uploaded grower documents across registration steps.
///
/// Key   = required_document server_id (from RequiredDocumentModel.serverId)
/// Value = serialised FileUploadResult: {fileName, base64, mimeType, fileSize}
class UploadedDocumentsNotifier
    extends Notifier<Map<String, Map<String, dynamic>>> {
  @override
  Map<String, Map<String, dynamic>> build() => {};

  void setDocuments(Map<String, Map<String, dynamic>> docs) => state = docs;
  void clear() => state = {};
}

final uploadedDocumentsProvider =
    NotifierProvider<
      UploadedDocumentsNotifier,
      Map<String, Map<String, dynamic>>
    >(UploadedDocumentsNotifier.new);

/// State for registration submission
class RegistrationSubmissionState {
  final bool isLoading;
  final bool isSuccess;
  final String? errorMessage;
  final int? registrationId;

  /// Non-null when the form was opened for editing an existing record.
  final int? editingId;

  const RegistrationSubmissionState({
    this.isLoading = false,
    this.isSuccess = false,
    this.errorMessage,
    this.registrationId,
    this.editingId,
  });

  RegistrationSubmissionState copyWith({
    bool? isLoading,
    bool? isSuccess,
    String? errorMessage,
    int? registrationId,
    int? editingId,
    bool clearEditingId = false,
  }) {
    return RegistrationSubmissionState(
      isLoading: isLoading ?? this.isLoading,
      isSuccess: isSuccess ?? this.isSuccess,
      errorMessage: errorMessage,
      registrationId: registrationId ?? this.registrationId,
      editingId: clearEditingId ? null : (editingId ?? this.editingId),
    );
  }
}

/// Notifier for handling registration submission
class RegistrationSubmissionNotifier
    extends Notifier<RegistrationSubmissionState> {
  @override
  RegistrationSubmissionState build() {
    return const RegistrationSubmissionState();
  }

  /// Submits the complete registration to local database
  ///
  /// Collects data from all step notifiers (profile, farm, details),
  /// validates completeness, converts to database format, and saves
  /// with transaction integrity.
  ///
  /// Parameters:
  /// - [dynamicFieldValues]: Map of field_id -> value for dynamic form responses
  /// - [sessionId]: Optional session ID for batch tracking
  /// - [agentId]: Optional agent ID
  /// - [certificateId]: Optional certificate ID
  ///
  /// Returns true if successful, false otherwise
  Future<bool> submitRegistration({
    Map<String, dynamic>? dynamicFieldValues,
    String? sessionId,
    String? agentId,
    String? certificateId,
    bool requiresFarmCapture = true,
  }) async {
    try {
      state = state.copyWith(isLoading: true, errorMessage: null);

      // 1. Collect data from all notifiers
      final profileData = ref.read(profileDataProvider);
      final savedFarms = ref.read(savedFarmsProvider);
      final detailsData = ref.read(detailsDataProvider);

      // DEBUG: Log all collected data before validation
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      debugPrint('[Submit] 🔍 Validating registration data...');
      debugPrint('[Submit] 👤 PROFILE DATA:');
      debugPrint(
        '[Submit]   firstName   = "${profileData.firstName}" (empty: ${profileData.firstName.isEmpty})',
      );
      debugPrint(
        '[Submit]   lastName    = "${profileData.lastName}" (empty: ${profileData.lastName.isEmpty})',
      );
      debugPrint(
        '[Submit]   phoneNumber = "${profileData.phoneNumber}" (empty: ${profileData.phoneNumber.isEmpty})',
      );
      debugPrint('[Submit]   email       = "${profileData.email}"');
      debugPrint('[Submit]   address     = "${profileData.address}"');
      debugPrint('[Submit]   idNumber    = "${profileData.idNumber}"');
      debugPrint(
        '[Submit]   villageId   = "${profileData.villageId}" (null: ${profileData.villageId == null}, empty: ${profileData.villageId?.isEmpty})',
      );
      debugPrint('[Submit]   isValid     = ${profileData.isValid}');
      debugPrint('[Submit] 🌾 SAVED FARMS: ${savedFarms.length}');
      for (var i = 0; i < savedFarms.length; i++) {
        final f = savedFarms[i];
        debugPrint(
          '[Submit]   Farm $i: size=${f.totalFarmSize} ${f.sizeUnit}, '
          'crops=${f.crops.length}, boundary=${f.boundary.length}, '
          'village=${f.villageId}',
        );
      }
      debugPrint('[Submit] 📋 DETAILS DATA:');
      debugPrint('[Submit]   agreedToTerms = ${detailsData.agreedToTerms}');
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');

      // 2. Validate data completeness
      if (!profileData.isValid) {
        debugPrint('[Submit] ❌ PROFILE VALIDATION FAILED:');
        if (profileData.firstName.isEmpty) {
          debugPrint('[Submit]   → firstName is EMPTY');
        }
        if (profileData.lastName.isEmpty) {
          debugPrint('[Submit]   → lastName is EMPTY');
        }
        if (profileData.phoneNumber.isEmpty) {
          debugPrint('[Submit]   → phoneNumber is EMPTY');
        }
        if (profileData.villageId == null) {
          debugPrint('[Submit]   → villageId is NULL');
        }
        if (profileData.villageId != null && profileData.villageId!.isEmpty) {
          debugPrint('[Submit]   → villageId is EMPTY STRING');
        }
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Profile data is incomplete',
        );
        return false;
      }
      debugPrint('[Submit] ✅ Profile data is valid');

      if (requiresFarmCapture && savedFarms.isEmpty) {
        debugPrint('[Submit] ❌ NO FARMS SAVED');
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Please add at least one farm',
        );
        return false;
      }
      debugPrint('[Submit] ✅ ${savedFarms.length} farm(s) saved');

      if (!detailsData.agreedToTerms) {
        debugPrint('[Submit] ❌ TERMS NOT AGREED');
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Must agree to terms and conditions',
        );
        return false;
      }
      debugPrint('[Submit] ✅ Terms agreed');

      // 3. Convert profile data to database format
      final profileMap = profileData.toDbMap();

      // 4. Convert all saved farms to database format
      final farmMaps = savedFarms.map(_convertSavedFarmToDbMap).toList();

      // 5. Convert dynamic fields — two flavours:
      //   • dbList  — full JSON for file fields (used for local DB)
      //   • apiList — base64-only (used for debug / future API payload)
      final normalizedDynamicFieldValues =
          await _normalizeDynamicLocationValues(dynamicFieldValues);
      final dynamicFieldsDbList = _convertDynamicFieldsToDbList(
        normalizedDynamicFieldValues,
      );
      final dynamicFieldsList = _convertDynamicFieldsToList(
        normalizedDynamicFieldValues,
      );

      // 5b. Convert uploaded documents to database format
      final uploadedDocs = ref.read(uploadedDocumentsProvider);
      final documentsList = _convertDocumentsToList(uploadedDocs);
      debugPrint('[Submit] 📎 Documents to save: ${documentsList.length}');

      // 6. Save to database
      final repository = ref.read(localRegistrationRepositoryProvider);

      // DEBUG: Log what we're about to insert
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      debugPrint('[Submit] 💾 SAVING TO DATABASE...');
      debugPrint('[Submit] 📝 Profile Map: $profileMap');
      for (var i = 0; i < farmMaps.length; i++) {
        debugPrint('[Submit] 🌾 Farm $i Map: ${farmMaps[i]}');
      }
      if (dynamicFieldsList.isNotEmpty) {
        debugPrint(
          '[Submit] 📋 Dynamic Fields: ${_summarizeDynamicFields(dynamicFieldsList)}',
        );
      }
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');

      late final int regId;
      if (state.editingId != null) {
        await repository.updateRegistration(
          state.editingId!,
          profile: profileMap,
          farms: farmMaps,
          documents: documentsList.isNotEmpty ? documentsList : null,
          dynamicFields: dynamicFieldsDbList.isNotEmpty
              ? dynamicFieldsDbList
              : null,
        );
        regId = state.editingId!;
      } else {
        regId = await repository.saveRegistration(
          profile: profileMap,
          farms: farmMaps,
          documents: documentsList.isNotEmpty ? documentsList : null,
          dynamicFields: dynamicFieldsDbList.isNotEmpty
              ? dynamicFieldsDbList
              : null,
          sessionId: sessionId,
          agentId: agentId,
          certificateId: certificateId,
        );
      }

      // DEBUG: Log what was actually saved by reading it back
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      debugPrint('[Submit] ✅ SAVED! Registration ID: $regId');
      try {
        final saved = await repository.getRegistrationWithDetails(regId);
        if (saved != null) {
          debugPrint('[Submit] 📦 SAVED REGISTRATION:');
          saved.forEach((key, value) {
            if (key == 'farms' ||
                key == 'documents' ||
                key == 'dynamic_fields') {
              final list = value as List;
              debugPrint('[Submit]   $key: ${list.length} records');
              for (var i = 0; i < list.length; i++) {
                debugPrint(
                  '[Submit]     [$i]: ${_summarizeSavedValue(list[i])}',
                );
              }
            } else {
              debugPrint('[Submit]   $key: $value');
            }
          });
        }
      } catch (e) {
        debugPrint('[Submit] ⚠️ Could not read back saved data: $e');
      }
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');

      // Invalidate dashboard providers so they refresh
      ref.invalidate(pendingCountProvider);
      ref.invalidate(registeredGrowersProvider);
      ref.invalidate(totalGrowersCountProvider);
      ref.invalidate(syncedGrowersCountProvider);
      // Invalidate the cached detail sheet so re-opening it shows updated data
      ref.invalidate(growerDetailsProvider(regId));

      state = state.copyWith(
        isLoading: false,
        isSuccess: true,
        registrationId: regId,
      );

      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to save registration: ${e.toString()}',
      );
      return false;
    }
  }

  /// Converts a SavedFarm model to database map format
  Map<String, dynamic> _convertSavedFarmToDbMap(SavedFarm farm) {
    // Convert boundary points to JSON
    final boundaryJson = jsonEncode(
      farm.boundary.map((point) {
        return {'latitude': point.latitude, 'longitude': point.longitude};
      }).toList(),
    );

    return {
      'farm_size': farm.totalFarmSize,
      'size_unit': farm.sizeUnit,
      'boundary_points': boundaryJson,
      'cultivated_area': farm.cultivatedArea,
      'land_ownership': farm.landOwnership.isNotEmpty
          ? farm.landOwnership
          : null,
      'current_land_use': farm.currentLandUse.isNotEmpty
          ? farm.currentLandUse
          : null,
      'soil_type': farm.soilType.isNotEmpty ? farm.soilType : null,
      'farming_type': farm.farmingType.isNotEmpty ? farm.farmingType : null,
      'soil_tested': farm.soilTested ? 1 : 0,
      'village_id': farm.villageId,
      'attachment_path': farm.attachmentBase64 ?? farm.attachmentFileName,
      'attachment_type': farm.attachmentType,
      'crops': farm.crops
          .map((c) => {'crop_id': c.cropId, 'crop_name': c.cropName})
          .toList(),
    };
  }

  /// Converts uploaded documents map to list format for database.
  ///
  /// Stores base64-encoded file content in the file_path column so it
  /// survives after the temporary picker file is cleaned up by the OS.
  List<Map<String, dynamic>> _convertDocumentsToList(
    Map<String, Map<String, dynamic>> docs,
  ) {
    return docs.entries.where((e) => e.value.isNotEmpty).map((entry) {
      final docId = entry.key; // server_id of required_document
      final fileData = entry.value; // FileUploadResult.toJson() map
      return {
        'document_type_id': docId,
        'file_name': fileData['fileName'] as String? ?? 'unknown',
        // store base64 in file_path for reliable retrieval at sync time
        'file_path': fileData['base64'] as String? ?? '',
        'mime_type': fileData['mimeType'] as String?,
        'file_size': fileData['fileSize'] as int?,
      };
    }).toList();
  }

  /// Converts dynamic field values map to list format for the API payload.
  /// For DOCUMENT/FILE type fields the widget stores a Map
  /// (FileUploadResult.toJson). We extract just the base64 string.
  List<Map<String, dynamic>> _convertDynamicFieldsToList(
    Map<String, dynamic>? values,
  ) {
    if (values == null || values.isEmpty) return [];

    return values.entries.map((entry) {
      dynamic value = entry.value;
      // File-type fields are stored as a Map from FileUploadResult.toJson()
      if (value is Map) {
        value = value['base64'] as String? ?? value.toString();
      }
      return {'field_id': entry.key, 'field_value': value?.toString()};
    }).toList();
  }

  /// Converts dynamic field values map to list format for local DB storage.
  /// For DOCUMENT/FILE type fields the FULL JSON is preserved as a string so
  /// the file info (fileName, mimeType, fileSize, base64) can be restored
  /// when the user edits the registration later.
  List<Map<String, dynamic>> _convertDynamicFieldsToDbList(
    Map<String, dynamic>? values,
  ) {
    if (values == null || values.isEmpty) return [];

    return values.entries.map((entry) {
      dynamic value = entry.value;
      if (value is Map) {
        value = jsonEncode(value); // store full JSON so edit can reconstruct
      }
      return {'field_id': entry.key, 'field_value': value?.toString()};
    }).toList();
  }

  Future<Map<String, dynamic>?> _normalizeDynamicLocationValues(
    Map<String, dynamic>? values,
  ) async {
    if (values == null || values.isEmpty) return values;

    final normalized = Map<String, dynamic>.from(values);
    final serviceRepo = ref.read(localServiceRepositoryProvider);
    final locationRepo = ref.read(localLocationRepositoryProvider);
    final serviceFields = await serviceRepo.getActiveServiceFields();

    for (final field in serviceFields) {
      if (field.fieldType.toUpperCase() != 'LOCATION') continue;

      final value = normalized[field.serverId];
      if (value is! String || value.trim().isEmpty || value.contains(',')) {
        continue;
      }

      final hierarchyNamePath = await locationRepo.getAdministrativeNamePath(
        value,
      );
      if (hierarchyNamePath != null) {
        normalized[field.serverId] = hierarchyNamePath;
      }
    }

    return normalized;
  }

  List<Map<String, dynamic>> _summarizeDynamicFields(
    List<Map<String, dynamic>> fields,
  ) {
    return fields.map((field) {
      final summarized = Map<String, dynamic>.from(field);
      summarized['field_value'] = _summarizePossibleBase64(
        summarized['field_value'],
      );
      return summarized;
    }).toList();
  }

  dynamic _summarizeSavedValue(dynamic value) {
    if (value is Map) {
      return value.map((key, item) {
        final normalizedKey = key.toString().toLowerCase();
        if (normalizedKey == 'file_path' ||
            normalizedKey == 'field_value' ||
            normalizedKey == 'base64') {
          return MapEntry(key, _summarizePossibleBase64(item));
        }
        return MapEntry(key, _summarizeSavedValue(item));
      });
    }
    if (value is List) {
      return value.map(_summarizeSavedValue).toList();
    }
    return value;
  }

  dynamic _summarizePossibleBase64(dynamic value) {
    if (value is! String || value.isEmpty) return value;

    if (value.startsWith('{')) {
      try {
        return _summarizeSavedValue(jsonDecode(value));
      } catch (_) {
        return value;
      }
    }

    if (_looksLikeEncodedFile(value)) {
      return '[base64 ${value.length} chars]';
    }
    return value;
  }

  bool _looksLikeEncodedFile(String value) {
    return value.length > 256 &&
        RegExp(r'^[A-Za-z0-9+/=\r\n]+$').hasMatch(value);
  }

  /// Loads an existing PENDING registration into the form providers so the
  /// user can edit it. Sets [state.editingId] so that [submitRegistration]
  /// will call UPDATE instead of INSERT.
  Future<bool> loadForEdit(int id) async {
    try {
      state = state.copyWith(isLoading: true, errorMessage: null);

      final repository = ref.read(localRegistrationRepositoryProvider);
      final registration = await repository.getRegistrationWithDetails(id);
      if (registration == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Registration not found',
        );
        return false;
      }

      // 1. Populate profile fields
      final pn = ref.read(profileDataProvider.notifier);
      pn.reset();
      pn.updateApplicantType(registration['applicant_type'] as String?);
      pn.updateFirstName(registration['first_name'] as String? ?? '');
      pn.updateLastName(registration['last_name'] as String? ?? '');
      pn.updatePhoneNumber(registration['phone_number'] as String? ?? '');
      pn.updateIdNumber(registration['id_number'] as String? ?? '');
      pn.updateEmail(registration['email'] as String? ?? '');
      pn.updateAddress(registration['address'] as String? ?? '');
      pn.updateBusinessName(registration['business_name'] as String? ?? '');
      pn.updateTinNumber(registration['tin_number'] as String? ?? '');
      // Ward must be set before village (ward change resets village)
      final wardId = registration['ward_id'] as String?;
      if (wardId != null && wardId.isNotEmpty) {
        pn.updateWardId(wardId);
      }
      pn.updateVillageId(registration['village_id'] as String?);

      // 2. Populate documents (includes base64 content)
      final docsWithContent = await repository.getDocumentsWithContent(id);
      final docsMap = <String, Map<String, dynamic>>{};
      for (final doc in docsWithContent) {
        final docId = doc['document_type_id'] as String?;
        if (docId != null) {
          docsMap[docId] = {
            'fileName': doc['file_name'] as String? ?? 'attachment',
            'base64': doc['file_path'] as String? ?? '',
            'mimeType': doc['mime_type'] as String?,
            'fileSize': doc['file_size'] as int?,
            'filePath': '',
          };
        }
      }
      ref.read(uploadedDocumentsProvider.notifier).setDocuments(docsMap);

      // 2b. Populate dynamic field values
      final dynamicFieldsRaw =
          registration['dynamic_fields'] as List<dynamic>? ?? [];
      final dynamicFieldsMap = <String, dynamic>{};
      for (final fieldRaw in dynamicFieldsRaw) {
        final f = fieldRaw as Map<String, dynamic>;
        final fieldId = f['field_id'] as String?;
        final fieldValue = f['field_value'];
        if (fieldId != null && fieldValue != null) {
          // File fields stored as full JSON — restore to Map so widgets can
          // display existing file name / preview.
          if (fieldValue is String && fieldValue.startsWith('{')) {
            try {
              dynamicFieldsMap[fieldId] =
                  jsonDecode(fieldValue) as Map<String, dynamic>;
            } catch (_) {
              dynamicFieldsMap[fieldId] = fieldValue;
            }
          } else {
            dynamicFieldsMap[fieldId] = fieldValue;
          }
        }
      }
      ref.read(savedDynamicFieldsProvider.notifier).setFields(dynamicFieldsMap);

      // 3. Populate farms
      ref.read(savedFarmsProvider.notifier).reset();
      final farmsData = registration['farms'] as List<dynamic>? ?? [];
      for (final farmRaw in farmsData) {
        final farm = farmRaw as Map<String, dynamic>;

        // Parse boundary points from JSON string or List
        final boundaryRaw = farm['boundary_points'];
        final List<BoundaryPoint> boundary = [];
        if (boundaryRaw != null) {
          try {
            final List<dynamic> pts = boundaryRaw is String
                ? jsonDecode(boundaryRaw) as List<dynamic>
                : boundaryRaw as List<dynamic>;
            for (final p in pts) {
              final pm = p as Map<String, dynamic>;
              boundary.add(
                BoundaryPoint(
                  latitude: (pm['latitude'] as num).toDouble(),
                  longitude: (pm['longitude'] as num).toDouble(),
                  order: pm['order'] as int?,
                ),
              );
            }
          } catch (e) {
            debugPrint('[loadForEdit] ⚠️ Failed to parse boundary: $e');
          }
        }

        // Parse crops from JSON string or List
        final cropsRaw = farm['crops'];
        final List<Crop> crops = [];
        if (cropsRaw != null) {
          try {
            final List<dynamic> cs = cropsRaw is String
                ? jsonDecode(cropsRaw) as List<dynamic>
                : cropsRaw as List<dynamic>;
            for (final c in cs) {
              final cm = c as Map<String, dynamic>;
              crops.add(
                Crop(
                  cropId: cm['crop_id'] as String? ?? '',
                  cropName:
                      cm['crop_name'] as String? ?? cm['name'] as String? ?? '',
                ),
              );
            }
          } catch (e) {
            debugPrint('[loadForEdit] ⚠️ Failed to parse crops: $e');
          }
        }

        final attachmentBase64 = farm['attachment_path'] as String?;
        final hasAttachment =
            attachmentBase64 != null && attachmentBase64.isNotEmpty;

        ref
            .read(savedFarmsProvider.notifier)
            .addFarm(
              SavedFarm(
                totalFarmSize: (farm['farm_size'] as num?)?.toDouble() ?? 0,
                sizeUnit: farm['size_unit'] as String? ?? 'ACRES',
                cultivatedArea:
                    (farm['cultivated_area'] as num?)?.toDouble() ?? 0,
                landOwnership: farm['land_ownership'] as String? ?? '',
                currentLandUse: farm['current_land_use'] as String? ?? '',
                soilType: farm['soil_type'] as String? ?? '',
                farmingType: farm['farming_type'] as String? ?? '',
                soilTested: (farm['soil_tested'] as int? ?? 0) == 1,
                villageId: farm['village_id'] as String?,
                wardId: farm['ward_id'] as String?,
                boundary: boundary,
                crops: crops,
                attachmentBase64: hasAttachment ? attachmentBase64 : null,
                attachmentFileName: hasAttachment
                    ? 'existing_attachment'
                    : null,
                attachmentType: farm['attachment_type'] as String?,
              ),
            );
      }

      // 4. Mark as editing
      state = state.copyWith(isLoading: false, editingId: id);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load registration: ${e.toString()}',
      );
      return false;
    }
  }

  /// Resets the submission state
  void reset() {
    state = const RegistrationSubmissionState();
  }

  /// Resets all form data (clears all notifiers)
  void resetAllFormData() {
    ref.read(profileDataProvider.notifier).reset();
    ref.read(farmDataProvider.notifier).reset();
    ref.read(savedFarmsProvider.notifier).reset();
    ref.read(detailsDataProvider.notifier).reset();
    ref.read(uploadedDocumentsProvider.notifier).clear();
    ref.read(savedDynamicFieldsProvider.notifier).clear();
    reset();
  }
}

/// Provider for registration submission
final registrationSubmissionNotifierProvider =
    NotifierProvider<
      RegistrationSubmissionNotifier,
      RegistrationSubmissionState
    >(() {
      return RegistrationSubmissionNotifier();
    });
