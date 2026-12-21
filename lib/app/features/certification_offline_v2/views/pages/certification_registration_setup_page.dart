import 'package:copramis_tool/app/core/utils/validators/numeric_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/operation_field_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/location_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/file_size_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/dropdown_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/tin_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/nin_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/name_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/email_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/business_name_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/brela_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/address_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/account_identifier_validator.dart';
import 'package:copramis_tool/app/shared/widgets/modals/modal_sheet.dart';

import 'package:copramis_tool/app/core/services/file/file_upload_service.dart';
import 'package:copramis_tool/app/core/utils/validators/certification_v2_phone.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/party_document_requirement.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/producer_farm_draft.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/warehouse_draft.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/providers/certification_v2_state.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/account_step.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/certification_registration_success_dialog.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/operation_details_step.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/profile_step.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/site_step.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
import '../widgets/registration_stepper/registration_issue.dart';
import '../widgets/registration_stepper/registration_issues_sheet.dart';
import 'package:copramis_tool/app/shared/state/stepper_state.dart';
import 'package:copramis_tool/app/shared/widgets/navigation/horizontal_stepper_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Coordinates the registration stepper; individual steps live in focused widgets.
class CertificationRegistrationLaunch {
  const CertificationRegistrationLaunch({
    required this.operation,
    this.draft,
    this.references,
  });

  final OfflineOperation operation;
  final Map<String, dynamic>? draft;
  final Map<String, dynamic>? references;
}

class CertificationRegistrationSetupPage extends ConsumerStatefulWidget {
  const CertificationRegistrationSetupPage({
    super.key,
    required this.operation,
    this.draft,
    this.references,
    this.repository,
  });
  final OfflineOperation operation;
  final Map<String, dynamic>? draft;
  final Map<String, dynamic>? references;
  final CertificationV2LocalRepository? repository;

  @override
  ConsumerState<CertificationRegistrationSetupPage> createState() =>
      _CertificationRegistrationSetupPageState();
}

class _CertificationRegistrationSetupPageState
    extends ConsumerState<CertificationRegistrationSetupPage> {
  late final _repository =
      widget.repository ?? CertificationV2LocalRepository();
  final _siteEditor = GlobalKey<RegistrationSiteEditorState>();
  final _anchors = <String, GlobalKey>{};
  bool _submitted = false;
  bool _referencesReady = false;
  bool _referencesFailed = false;
  String? _actionError;
  Map<String, dynamic> _siteDraft = const {};
  final _username = TextEditingController();
  final _existingEmail = TextEditingController();
  bool _useExistingEmail = false;

  String get _existingAccountValue =>
      _useExistingEmail ? _existingEmail.text : _username.text;
  final _accountEmail = TextEditingController();
  final _accountPhone = TextEditingController();
  final _accountIdentityValue = TextEditingController();
  final _accountFirstName = TextEditingController();
  final _accountMiddleName = TextEditingController();
  final _accountLastName = TextEditingController();
  final _identityNumber = TextEditingController();
  final _profileFirstName = TextEditingController();
  final _profileMiddleName = TextEditingController();
  final _profileLastName = TextEditingController();
  final _profilePhone = TextEditingController();
  final _businessName = TextEditingController();
  final _tradingName = TextEditingController();
  final _tinNumber = TextEditingController();
  final _ninNumber = TextEditingController();
  final _brelaNumber = TextEditingController();
  final _profileEmail = TextEditingController();
  final _alternatePhone = TextEditingController();
  final _profileAddress = TextEditingController();
  final _dynamicControllers = <String, TextEditingController>{};

  int _step = 0;
  bool _hasAccount = false;
  bool _hasProfile = false;
  bool _hasProfileIdentifier = true;
  bool _saving = false;
  bool _submitting = false;
  bool _transitioning = false;
  String _identityType = 'NIDA';
  String? _accountIdentityType;
  String _partyType = 'INDIVIDUAL';
  String? _accountSex;
  String? _accountAgeGroup;
  String? _profileWardId;
  String? _profileVillageId;
  String? _amcosId;
  bool _belongsToAmcos = false;
  List<RegistrationReferenceOption> _amcos = const [];
  List<RegistrationReferenceOption> _dynamicFields = const [];
  List<RegistrationReferenceOption> _requiredDocumentFields = const [];
  List<RegistrationReferenceOption> _crops = const [];
  List<RegistrationReferenceOption> _villages = const [];
  List<RegistrationReferenceOption> _wards = const [];
  List<RegistrationReferenceOption> _warehouseActivities = const [];
  List<ProducerFarmDraft> _farms = const [];
  List<WarehouseDraft> _warehouses = const [];
  List<PartyDocumentRequirement> _documents = const [];
  Map<String, FileUploadResult?> _documentFiles = const {};
  Map<String, FileUploadResult?> _applicationDocumentFiles = const {};
  FileUploadResult? _producerPhoto;
  final _restoredDynamicValues = <String, String>{};
  String? _draftId;

  bool get _isProducer =>
      widget.operation.registrationType == OfflineRegistrationType.producer;
  String get _subject => _isProducer ? 'Producer' : 'Warehouse Owner';

  @override
  void initState() {
    super.initState();
    _restoreDraft();
    _initialisePhoneDefaults();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final stepper = ref.read(stepperProvider.notifier);
      stepper.reset();
      stepper.initializeSteps([
        for (var index = 0; index < _stepLabels.length; index++)
          StepData(label: _stepLabels[index], stepNumber: index + 1),
      ]);
      stepper.goToStep(_step + 1);
      for (var index = 1; index <= _step; index++) {
        stepper.markStepCompleted(index);
      }
    });
    for (final controller in _draftControllers.values) {
      controller.addListener(_refreshIssues);
    }
    final references = widget.references;
    if (references != null) {
      _applyOperationReferences(references);
    } else {
      _loadOperationReferences();
    }
  }

  Map<String, TextEditingController> get _draftControllers => {
    'username': _username,
    'existingEmail': _existingEmail,
    'accountEmail': _accountEmail,
    'accountPhone': _accountPhone,
    'accountIdentityValue': _accountIdentityValue,
    'accountFirstName': _accountFirstName,
    'accountMiddleName': _accountMiddleName,
    'accountLastName': _accountLastName,
    'identityNumber': _identityNumber,
    'profileFirstName': _profileFirstName,
    'profileMiddleName': _profileMiddleName,
    'profileLastName': _profileLastName,
    'businessName': _businessName,
    'tradingName': _tradingName,
    'tinNumber': _tinNumber,
    'ninNumber': _ninNumber,
    'brelaNumber': _brelaNumber,
    'profileEmail': _profileEmail,
    'profilePhone': _profilePhone,
    'alternatePhone': _alternatePhone,
    'profileAddress': _profileAddress,
  };

  void _refreshIssues() {
    if (mounted) setState(() {});
  }

  void _initialisePhoneDefaults() {
    if (_username.text.trim().isEmpty) _username.text = '255';
    for (final controller in [_accountPhone, _profilePhone, _alternatePhone]) {
      if (controller.text.trim().isEmpty) controller.text = '0';
    }
  }

  void _restoreDraft() {
    final draft = widget.draft;
    if (draft == null) return;
    final payload = draft['payload'] as Map<String, dynamic>? ?? const {};
    final account = payload['account'] as Map<String, dynamic>? ?? const {};
    final party = payload['party'] as Map<String, dynamic>? ?? const {};
    final identifiers =
        payload['partyIdentifiers'] as Map<String, dynamic>? ?? const {};
    _draftId = draft['client_item_id']?.toString();
    _hasAccount = payload['accountStatus'] == 'EXISTS';
    _hasProfile = payload['partyExists'] is bool
        ? payload['partyExists'] as bool
        : identifiers.isNotEmpty;
    _hasProfileIdentifier = identifiers.isNotEmpty;
    final existingAccount = account['username']?.toString() ?? '';
    _useExistingEmail = existingAccount.contains('@');
    if (_useExistingEmail) {
      _existingEmail.text = existingAccount;
    } else {
      _username.text = existingAccount;
    }
    _accountIdentityType = account['identityType']?.toString();
    _accountIdentityValue.text = account['identityValue']?.toString() ?? '';
    _accountFirstName.text = account['firstName']?.toString() ?? '';
    _accountMiddleName.text = account['middleName']?.toString() ?? '';
    _accountLastName.text = account['lastName']?.toString() ?? '';
    _accountPhone.text = CertificationV2Phone.localDisplay(
      account['phone']?.toString(),
    );
    _accountEmail.text = account['email']?.toString() ?? '';
    _accountSex = account['sex']?.toString();
    _accountAgeGroup = account['ageGroup']?.toString();
    _identityType = identifiers.containsKey('tinNumber')
        ? 'TIN'
        : identifiers.containsKey('businessRegistrationNumber')
        ? 'BRELA'
        : 'NIDA';
    _identityNumber.text =
        (identifiers['nin'] ??
                identifiers['tinNumber'] ??
                identifiers['businessRegistrationNumber'] ??
                '')
            .toString();
    // Warehouse-owner uploads require a TIN. Old drafts that used NIDA or
    // BRELA must be corrected rather than accidentally submitting that value
    // as a TIN on their next edit.
    if (!_isProducer && _identityType != 'TIN') {
      _identityType = 'TIN';
      _identityNumber.clear();
    }
    _partyType = party['partyType']?.toString() ?? 'INDIVIDUAL';
    // Preserve legacy combined names for the user to review and separate.
    _profileFirstName.text = party['legalName']?.toString() ?? '';
    _businessName.text = party['legalName']?.toString() ?? '';
    _tradingName.text = party['tradingName']?.toString() ?? '';
    _tinNumber.text = party['tinNumber']?.toString() ?? '';
    _ninNumber.text = party['nin']?.toString() ?? '';
    _brelaNumber.text = party['businessRegistrationNumber']?.toString() ?? '';
    _profileEmail.text = party['email']?.toString() ?? '';
    _profilePhone.text = CertificationV2Phone.localDisplay(
      party['phoneNumber']?.toString(),
    );
    _alternatePhone.text = CertificationV2Phone.localDisplay(
      party['alternatePhoneNumber']?.toString(),
    );
    _profileAddress.text = party['physicalAddress']?.toString() ?? '';
    _profileWardId = party['wardId']?.toString();
    _profileVillageId = party['villageId']?.toString();
    final producer = payload['producer'] as Map<String, dynamic>?;
    _belongsToAmcos = producer?['belongsToAmcos'] == true;
    _amcosId = producer?['primaryAmcosId']?.toString();
    final warehouse = payload['warehouse'] as Map<String, dynamic>?;
    _warehouses = (warehouse?['rows'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (row) => WarehouseDraft.fromPayload(Map<String, dynamic>.from(row)),
        )
        .toList();
    _farms = (producer?['farms'] as List? ?? const [])
        .whereType<Map>()
        .map((farm) => _farmFromPayload(Map<String, dynamic>.from(farm)))
        .whereType<ProducerFarmDraft>()
        .toList();
    final picture = producer?['picture'] as Map?;
    if (picture != null &&
        picture['documentBase64']?.toString().isNotEmpty == true) {
      _producerPhoto = FileUploadResult.fromJson({
        'fileName': picture['documentName'] ?? 'producer_photo.jpg',
        'base64': picture['documentBase64'],
        'mimeType': picture['documentMimeType'] ?? 'image/jpeg',
        'fileSize': (picture['documentBase64'].toString().length * 3) ~/ 4,
        'filePath': '',
      });
    }
    _restoredDynamicValues.addEntries(
      (payload['attributes'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (attribute) => MapEntry(
              attribute['fieldCode']?.toString() ?? '',
              attribute['valueText']?.toString() ?? '',
            ),
          )
          .where((entry) => entry.key.isNotEmpty),
    );
    _applicationDocumentFiles = {
      for (final raw
          in (payload['attributes'] as List? ?? const []).whereType<Map>())
        if (raw['fieldCode']?.toString().isNotEmpty == true &&
            raw['documentBase64']?.toString().isNotEmpty == true)
          raw['fieldCode'].toString(): FileUploadResult.fromJson({
            'fileName': raw['documentName'],
            'base64': raw['documentBase64'],
            'mimeType': raw['documentMimeType'],
            'fileSize': raw['documentSizeBytes'],
          }),
    };
    _documentFiles = {
      for (final raw
          in (party['documents'] as List? ?? const []).whereType<Map>())
        if (raw['documentCode']?.toString().isNotEmpty == true)
          raw['documentCode'].toString(): FileUploadResult.fromJson({
            'fileName': raw['fileName'] ?? raw['documentName'],
            'base64': raw['fileContentBase64'],
            'mimeType': raw['contentType'],
            'fileSize': raw['fileSize'] ?? 0,
            'filePath': raw['filePath'] ?? '',
          }),
    };
    final local = payload['_localDraft'];
    if (local is Map<String, dynamic>) {
      final step = local['step'];
      if (step is int && step >= 0 && step < 4) _step = step;
      final text = local['text'] as Map? ?? const {};
      if (!text.containsKey('profileFirstName') && text['fullName'] is String) {
        _profileFirstName.text = text['fullName'] as String;
      }
      for (final entry in _draftControllers.entries) {
        final value = text[entry.key];
        if (value is String) entry.value.text = value;
      }
      _useExistingEmail =
          local['useExistingEmail'] as bool? ?? _useExistingEmail;
      // Older drafts kept both account identifier types in the username slot.
      if (!local.containsKey('useExistingEmail') &&
          _username.text.contains('@')) {
        _existingEmail.text = _username.text;
        _username.clear();
        _useExistingEmail = true;
      }
      _accountIdentityType = local['accountIdentityType'] as String?;
      _accountSex = local['accountSex'] as String?;
      _accountAgeGroup = local['accountAgeGroup'] as String?;
      _hasProfileIdentifier = local['hasProfileIdentifier'] == true;
      _identityType = _isProducer
          ? (local['identityType'] as String? ?? 'NIDA')
          : 'TIN';
      _partyType = local['partyType'] as String? ?? 'INDIVIDUAL';
      _profileWardId = local['wardId'] as String?;
      _profileVillageId = local['villageId'] as String?;
      final attributes = local['attributes'] as Map? ?? const {};
      for (final entry in attributes.entries) {
        _restoredDynamicValues[entry.key as String] = entry.value as String;
      }
      _siteDraft = local['site'] as Map<String, dynamic>? ?? const {};
      final hiddenDocuments = local['profileDocuments'] as Map? ?? const {};
      _documentFiles = {
        ..._documentFiles,
        for (final entry in hiddenDocuments.entries)
          entry.key.toString(): _fileFromDocument(entry.value),
      };
    }
  }

  ProducerFarmDraft? _farmFromPayload(Map<String, dynamic> farm) {
    final location = Map<String, dynamic>.from(
      farm['location'] as Map? ?? const {},
    );
    final crops = (farm['crops'] as List? ?? const [])
        .whereType<Map>()
        .map((crop) => crop['cropId']?.toString())
        .whereType<String>()
        .toList();
    final area = (farm['areaValue'] as num?)?.toDouble() ?? 0;
    final wardId = location['wardId']?.toString() ?? '';
    return ProducerFarmDraft(
      name: farm['farmName']?.toString() ?? '',
      wardId: wardId,
      villageId: location['villageId']?.toString(),
      areaValue: area,
      areaUnit: farm['areaUnit']?.toString() ?? 'ACRES',
      cultivatedAreaValue: (farm['cultivatedAreaValue'] as num?)?.toDouble(),
      landTenureCode: farm['landTenureCode']?.toString() ?? 'OWN',
      landTenureOther: farm['landTenureOther']?.toString(),
      farmingPractice: farm['farmingPractice']?.toString(),
      cropIds: crops,
      locationIds: {
        for (final key in ['regionId', 'districtId', 'councilId'])
          if (location[key] != null) key: location[key],
      },
      boundaryPoints: _boundaryPoints(location),
      boundaryCaptureMethod: farm['boundaryCaptureMethod']?.toString(),
      surveyDocument: _fileFromDocument(farm['surveyDocument']),
      farmPhoto: _fileFromDocument(farm['farmPhoto']),
    );
  }

  FileUploadResult? _fileFromDocument(Object? value) {
    if (value is! Map) return null;
    return FileUploadResult.fromJson({
      'fileName': value['documentName'],
      'base64': value['documentBase64'],
      'mimeType': value['documentMimeType'],
      'fileSize': value['documentSizeBytes'] ?? 0,
      'filePath': value['filePath'] ?? '',
    });
  }

  List<Map<String, double>> _boundaryPoints(Map<String, dynamic> location) {
    final geometry = location['boundaryGeoJson'] as Map?;
    final rings = geometry?['coordinates'] as List?;
    final ring = rings?.isNotEmpty == true ? rings!.first as List? : null;
    if (ring == null) return const [];
    final points = ring.whereType<List>().toList();
    final unique = points.length > 1
        ? points.sublist(0, points.length - 1)
        : points;
    return unique
        .where((point) => point.length >= 2)
        .map((point) {
          final longitude = point[0] as num?;
          final latitude = point[1] as num?;
          return longitude == null || latitude == null
              ? null
              : {
                  'longitude': longitude.toDouble(),
                  'latitude': latitude.toDouble(),
                };
        })
        .whereType<Map<String, double>>()
        .toList();
  }

  Future<void> _loadOperationReferences() async {
    try {
      final payloads = await Future.wait([
        _repository.loadReferenceData(
          operationId: widget.operation.id,
          kind: 'amcos',
        ),
        _repository.loadReferenceData(
          operationId: widget.operation.id,
          kind: 'field-specs',
        ),
        _repository.loadReferenceData(
          operationId: widget.operation.id,
          kind: 'crops',
        ),
        _repository.loadReferenceData(
          operationId: widget.operation.id,
          kind: 'locations',
        ),
        _repository.loadReferenceData(
          operationId: widget.operation.id,
          kind: 'documents',
        ),
        _repository.loadReferenceData(
          operationId: widget.operation.id,
          kind: 'warehouse-activities',
        ),
      ]);
      _applyOperationReferences({
        'amcos': payloads[0],
        'field-specs': payloads[1],
        'crops': payloads[2],
        'locations': payloads[3],
        'documents': payloads[4],
        'warehouse-activities': payloads[5],
      });
    } catch (_) {
      if (mounted) setState(() => _referencesFailed = true);
    }
  }

  void _applyOperationReferences(Map<String, dynamic> references) {
    // Current API: { version, cooperatives: [...] }. Keep `amcos` as a
    // fallback only so an already-synced older cache remains readable.
    final amcos = _toOptions(references['amcos'], const [
      'cooperatives',
      'amcos',
    ]);
    final fields = _toOptions(references['field-specs'], const [
      'fieldSpecs',
      'fields',
    ], useFieldCodeAsId: true);
    final attributeFields = fields
        .where((field) => field.data['fieldKind'] == 'ATTRIBUTE')
        .toList();
    final documentFields = fields
        .where((field) => field.data['fieldKind'] == 'DOCUMENT')
        .toList();
    final crops = _toOptions(references['crops'], const ['crops']);
    final villages = _toOptions(references['locations'], const ['villages']);
    // Current API separates the assigned ward scope from its ancestors:
    // { wards: [...], ancestors: [...], villages: [...] }.
    // `hierarchy` remains a fallback for a cache written by the previous API.
    final locationPayload = references['locations'];
    final assignedWards = _toOptions(locationPayload, const ['wards']);
    final wards = assignedWards.isNotEmpty
        ? assignedWards
        : _toOptions(locationPayload, const [
            'hierarchy',
          ]).where((location) => location.data['level'] == 'WARD').toList();
    final documents = _toDocuments(references['documents']);
    final warehouseActivities = _toWarehouseActivities(
      references['warehouse-activities'],
    );
    if (!mounted) return;
    setState(() {
      _referencesReady = true;
      _referencesFailed = false;
      _amcos = amcos;
      _dynamicFields = attributeFields;
      _requiredDocumentFields = documentFields;
      _crops = crops;
      _villages = villages;
      _wards = wards;
      _warehouseActivities = warehouseActivities;
      _documents = documents;
      for (final field in attributeFields) {
        _dynamicControllers.putIfAbsent(
          field.id,
          () => TextEditingController(
            text: _restoredDynamicValues[field.id] ?? '',
          )..addListener(_refreshIssues),
        );
      }
    });
  }

  List<RegistrationReferenceOption> _toOptions(
    dynamic payload,
    List<String> keys, {
    bool useFieldCodeAsId = false,
  }) {
    final rows = payload is List
        ? payload
        : payload is Map<String, dynamic>
        ? payload['content'] ??
              payload['data'] ??
              _firstList(payload, keys) ??
              const []
        : const [];
    if (rows is! List) return const [];
    return rows.whereType<Map>().map((row) {
      final value = Map<String, dynamic>.from(row);
      return RegistrationReferenceOption(
        // Field specifications must submit their wire fieldCode; UUIDs are
        // catalogue ids only. Crop responses use commonName, not name.
        id: '${useFieldCodeAsId ? value['fieldCode'] ?? value['id'] : value['id'] ?? value['fieldCode'] ?? value['code'] ?? value['name']}',
        label:
            '${value['label'] ?? value['commonName'] ?? value['name'] ?? value['displayName'] ?? value['code']}',
        wardId: value['wardId']?.toString(),
        data: value,
      );
    }).toList();
  }

  List<dynamic>? _firstList(Map<String, dynamic> payload, List<String> keys) {
    for (final key in keys) {
      if (payload[key] is List) return payload[key] as List;
    }
    return null;
  }

  List<RegistrationReferenceOption> _toWarehouseActivities(dynamic payload) {
    final rows = payload is List
        ? payload
        : payload is Map<String, dynamic>
        ? payload['content'] ?? payload['data'] ?? const []
        : const [];
    if (rows is! List) return const [];
    return rows.whereType<Map>().expand((rawDomain) {
      final domain = Map<String, dynamic>.from(rawDomain);
      final domainName = domain['domainName']?.toString() ?? 'Warehouse';
      final activities = domain['activities'];
      if (activities is! List) return const <RegistrationReferenceOption>[];
      return activities.whereType<Map>().map((rawActivity) {
        final activity = Map<String, dynamic>.from(rawActivity);
        return RegistrationReferenceOption(
          id: activity['id'].toString(),
          label: '$domainName · ${activity['name'] ?? 'Activity'}',
          data: {
            'domainId': domain['domainId'],
            'domainName': domainName,
            'activityName': activity['name']?.toString() ?? 'Activity',
          },
        );
      });
    }).toList();
  }

  List<PartyDocumentRequirement> _toDocuments(dynamic payload) {
    final rows = payload is List
        ? payload
        : payload is Map<String, dynamic>
        ? payload['content'] ?? payload['data'] ?? const []
        : const [];
    if (rows is! List) return const [];
    return rows
        .whereType<Map>()
        .map(
          (row) =>
              PartyDocumentRequirement.fromJson(Map<String, dynamic>.from(row)),
        )
        .toList();
  }

  List<String> get _stepLabels => [
    'Account',
    'Business profile',
    _isProducer ? 'Farm' : 'Warehouse',
    _isProducer ? 'Details' : 'Review',
  ];

  Future<void> _next() async {
    if (_saving || _transitioning || _submitting) return;
    if (_step < 3) {
      await _moveTo(_step + 1);
      return;
    }
    setState(() {
      _submitting = true;
      _actionError = null;
    });
    List<RegistrationIssue> issues = const [];
    try {
      FocusManager.instance.primaryFocus?.unfocus();
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      if (!_referencesReady) {
        if (_referencesFailed) await _loadOperationReferences();
        if (!mounted) return;
        if (!_referencesReady) {
          setState(() {
            _actionError = _referencesFailed
                ? 'Registration requirements could not be loaded. Try again.'
                : 'Registration requirements are still loading.';
          });
          return;
        }
      }
      setState(() => _submitted = true);
      issues = _collectIssues();
      if (issues.isEmpty) {
        await _saveDraft(status: 'READY_TO_SYNC', closeAfterSave: true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
    if (mounted && issues.isNotEmpty) await _showIssueSheet();
  }

  Future<void> _moveTo(int target, {String? anchor}) async {
    if (_saving || _transitioning || _submitting) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final stepper = ref.read(stepperProvider.notifier);
    stepper.goToStep(target + 1);
    for (var index = 1; index <= target; index++) {
      stepper.markStepCompleted(index);
    }
    setState(() {
      _step = target;
      _transitioning = anchor != null;
      _actionError = null;
    });
    if (anchor == null) return;
    try {
      await _scrollTo(anchor);
    } finally {
      if (mounted) setState(() => _transitioning = false);
    }
  }

  Future<void> _scrollTo(String target) async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final anchor = _anchors[target]?.currentContext;
    if (anchor != null && anchor.mounted) {
      await Scrollable.ensureVisible(
        anchor,
        alignment: 0.1,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  List<RegistrationIssue> _collectIssues() {
    final issues = <RegistrationIssue>[];
    void add(int step, String target, String? message) {
      if (message != null) {
        issues.add((step: step, target: target, message: message));
      }
    }

    String? identity(String type, String value, {bool required = true}) =>
        switch (type) {
          'NIN' || 'NIDA' => validateNin(value, required: required),
          'TIN' => validateTin(value, required: required),
          'BRELA' => validateBrela(value, required: required),
          _ => 'Select an identity type.',
        };

    if (_hasAccount) {
      add(
        0,
        'account.username',
        validateAccountIdentifier(
          _existingAccountValue,
          isEmail: _useExistingEmail,
        ),
      );
    } else {
      add(
        0,
        'account.phone',
        CertificationV2Phone.validate(_accountPhone.text),
      );
      add(
        0,
        'account.firstName',
        validateName(_accountFirstName.text, label: 'First name'),
      );
      add(
        0,
        'account.middleName',
        validateName(
          _accountMiddleName.text,
          label: 'Middle name',
          required: false,
        ),
      );
      add(
        0,
        'account.lastName',
        validateName(_accountLastName.text, label: 'Last name'),
      );
      add(
        0,
        'account.email',
        validateEmail(_accountEmail.text, required: false),
      );
      add(0, 'account.sex', validateDropdown(_accountSex, label: 'gender'));
      add(
        0,
        'account.ageGroup',
        validateDropdown(_accountAgeGroup, label: 'age group'),
      );
      if (_accountIdentityValue.text.trim().isNotEmpty) {
        if (_accountIdentityType == null) {
          add(0, 'account.identityType', 'Select an identity type.');
        } else {
          add(
            0,
            'account.identityValue',
            identity(_accountIdentityType!, _accountIdentityValue.text),
          );
        }
      }
    }

    if (_hasProfile && _hasProfileIdentifier) {
      add(
        1,
        'profile.identityNumber',
        identity(_identityType, _identityNumber.text),
      );
    } else {
      if (_partyType == 'COMPANY') {
        add(
          1,
          'profile.businessName',
          validateBusinessName(
            _businessName.text,
            label: 'Legal business name',
          ),
        );
        add(
          1,
          'profile.tradingName',
          validateBusinessName(_tradingName.text, label: 'Trading name'),
        );
        add(
          1,
          'profile.brelaNumber',
          validateBrela(_brelaNumber.text),
        );
      } else {
        add(
          1,
          'profile.firstName',
          validateName(_profileFirstName.text, label: 'First name'),
        );
        add(
          1,
          'profile.middleName',
          validateName(_profileMiddleName.text, label: 'Middle name'),
        );
        add(
          1,
          'profile.lastName',
          validateName(_profileLastName.text, label: 'Last name'),
        );
        add(
          1,
          'profile.ninNumber',
          validateNin(_ninNumber.text, required: false),
        );
      }
      add(
        1,
        'profile.tinNumber',
        validateTin(
          _tinNumber.text,
          required: _partyType == 'COMPANY' || !_isProducer,
        ),
      );
      add(
        1,
        'profile.email',
        validateEmail(_profileEmail.text, required: false),
      );
      add(
        1,
        'profile.phone',
        CertificationV2Phone.validate(_profilePhone.text),
      );
      add(
        1,
        'profile.alternatePhone',
        CertificationV2Phone.validate(_alternatePhone.text, required: false),
      );
      add(1, 'profile.address', validateAddress(_profileAddress.text));
      add(1, 'profile.ward', validateWard(_profileWardId));
      add(1, 'profile.village', validateVillage(_profileVillageId));
      if (_profileWardId != null &&
          !_wards.any((ward) => ward.id == _profileWardId)) {
        add(1, 'profile.ward', 'Select a ward available for this operation.');
      }
      final selectedVillage = _villages.where(
        (village) => village.id == _profileVillageId,
      );
      if (_profileVillageId != null &&
          (selectedVillage.isEmpty ||
              (selectedVillage.first.wardId != null &&
                  selectedVillage.first.wardId != _profileWardId))) {
        add(1, 'profile.village', 'Select a village within the selected ward.');
      }
      for (final doc in _documents.where(
        (doc) => doc.partyType == _partyType,
      )) {
        final file = _documentFiles[doc.code];
        add(
          1,
          'profile.document.${doc.code}',
          file == null && doc.required
              ? 'Attach ${doc.name}.'
              : validateFileSize(file?.fileSize),
        );
      }
    }
    final editor = _siteEditor.currentState;
    final siteFields = editor?.fieldIssues ?? const <String, String>{};
    if (editor?.draftValues.isNotEmpty == true) {
      for (final field in siteFields.entries) {
        add(2, field.key, field.value);
      }
      if (siteFields.isEmpty) {
        add(
          2,
          'site.add',
          _isProducer
              ? 'Tap Add farm to include the farm in progress.'
              : 'Tap Add warehouse to include the warehouse in progress.',
        );
      }
    } else if (_isProducer ? _farms.isEmpty : _warehouses.isEmpty) {
      add(
        2,
        'site.add',
        _isProducer ? 'Add at least one farm.' : 'Add at least one warehouse.',
      );
    }
    for (var index = 0; index < _farms.length; index++) {
      final farm = _farms[index];
      final target = 'site.farm.$index';
      void check(String? message) {
        if (message != null) add(2, target, 'Farm ${index + 1}: $message');
      }

      check(
        validateBusinessName(farm.name, label: 'Farm name', required: false),
      );
      check(validateWard(farm.wardId));
      check(validateVillage(farm.villageId));
      check(
        validateNumeric(
          '${farm.areaValue}',
          label: 'Farm area',
          positive: true,
        ),
      );
      check(
        validateNumeric(
          farm.cultivatedAreaValue?.toString(),
          label: 'Cultivated area',
          required: false,
          positive: true,
          max: farm.areaValue,
        ),
      );
      if (farm.cropIds.isEmpty ||
          farm.cropIds.any((id) => !_crops.any((crop) => crop.id == id))) {
        check('Select available crops.');
      }
      if (farm.farmingPractice?.trim().isNotEmpty != true) {
        add(2, target, 'Select a farming practice for Farm ${index + 1}.');
      }
      if (farm.landTenureCode == 'OTHER' &&
          (farm.landTenureOther ?? '').trim().isEmpty) {
        check('Describe the land ownership.');
      }
      if (farm.boundaryPoints.length < 3) {
        check('Capture at least three farm boundary corners.');
      } else if (farm.boundaryPoints.any(
        (point) =>
            validateCoordinates(point['latitude'], point['longitude']) != null,
      )) {
        check('Capture valid farm boundary coordinates.');
      }
      if (farm.boundaryCaptureMethod == 'MANUAL_ENTRY' &&
          farm.surveyDocument == null) {
        check('Attach evidence for the manual boundary.');
      }
      check(validateFileSize(farm.surveyDocument?.fileSize));
      check(
        farm.farmPhoto == null
            ? 'Add a farm photo.'
            : validateFileSize(farm.farmPhoto!.fileSize),
      );
    }
    for (var index = 0; index < _warehouses.length; index++) {
      final warehouse = _warehouses[index];
      void check(String? message) {
        if (message != null) {
          add(2, 'site.warehouse.$index', 'Warehouse ${index + 1}: $message');
        }
      }

      check(
        validateBusinessName(warehouse.warehouseName, label: 'Warehouse name'),
      );
      check(validateAddress(warehouse.physicalAddress));
      check(validateWard(warehouse.wardId));
      check(
        validateNumeric(
          '${warehouse.capacityMt}',
          label: 'Storage capacity',
          positive: true,
        ),
      );
      check(validateCoordinates(warehouse.latitude, warehouse.longitude));
      if (!_warehouseActivities.any(
        (activity) => activity.id == warehouse.warehouseDomainActivityId,
      )) {
        check('Select an available warehouse activity.');
      }
      if (!const ['PRIVATE', 'GOVERNMENT'].contains(warehouse.ownershipType)) {
        check('Select the warehouse ownership.');
      }
    }
    if (_isProducer && _producerPhoto == null) {
      add(3, 'details.photo', 'Add a producer photo.');
    }
    if (_producerPhoto != null) {
      add(3, 'details.photo', validateFileSize(_producerPhoto!.fileSize));
    }
    for (final field in _dynamicFields) {
      final rawOptions = field.data['fieldOptions'] as List? ?? const [];
      final options = rawOptions
          .map(
            (option) => option is Map
                ? '${option['value'] ?? option['id'] ?? option['code'] ?? option['name']}'
                : '$option',
          )
          .toList();
      add(
        3,
        'details.attribute.${field.id}',
        validateOperationField(
          _dynamicControllers[field.id]?.text ?? '',
          label: field.label,
          type: field.data['dataType']?.toString() ?? 'TEXT',
          required: field.data['isRequired'] == true,
          options: options,
        ),
      );
    }
    for (final field in _requiredDocumentFields) {
      final file = _applicationDocumentFiles[field.id];
      add(
        3,
        'details.document.${field.id}',
        file == null && field.data['isRequired'] == true
            ? 'Attach ${field.label}.'
            : validateFileSize(file?.fileSize),
      );
    }
    return issues;
  }

  Map<String, dynamic> get _localDraft => {
    'step': _step,
    'useExistingEmail': _useExistingEmail,
    'text': _draftControllers.map(
      (key, controller) => MapEntry(key, controller.text),
    ),
    'accountIdentityType': _accountIdentityType,
    'accountSex': _accountSex,
    'accountAgeGroup': _accountAgeGroup,
    'hasProfileIdentifier': _hasProfileIdentifier,
    'identityType': _identityType,
    'partyType': _partyType,
    'wardId': _profileWardId,
    'villageId': _profileVillageId,
    'attributes': {
      ..._restoredDynamicValues,
      for (final entry in _dynamicControllers.entries)
        entry.key: entry.value.text,
    },
    'site': _siteEditor.currentState?.draftValues ?? _siteDraft,
    if (_hasProfile && _hasProfileIdentifier)
      'profileDocuments': {
        for (final entry in _documentFiles.entries)
          if (entry.value case final file?)
            entry.key: {
              'documentName': file.fileName,
              'documentBase64': file.base64String,
              'documentMimeType': file.mimeType,
              'documentSizeBytes': file.fileSize,
            },
      },
  };
  Future<void> _saveDraft({
    String status = 'DRAFT',
    bool closeAfterSave = false,
  }) async {
    if (_saving || _transitioning) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _saving = true;
      _actionError = null;
    });
    try {
      final payload = _payload();
      final original = widget.draft?['payload'];
      if (original is Map && original['applicantPartyId'] != null) {
        payload['applicantPartyId'] = original['applicantPartyId'];
        payload['partyExists'] = true;
        payload.remove('party');
        payload.remove('partyIdentifiers');
        payload.remove('account');
        payload.remove('accountStatus');
        if (original['uploadsToReattach'] != null) {
          payload['uploadsToReattach'] = original['uploadsToReattach'];
        }
      }
      if (status == 'DRAFT') payload['_localDraft'] = _localDraft;
      _draftId = await _repository.saveDraft(
        operationId: widget.operation.id,
        registrationType: _isProducer ? 'PRODUCER' : 'WAREHOUSE_OWNER',
        payload: payload,
        clientItemId: _draftId,
        status: status,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _actionError = closeAfterSave
            ? 'Could not save the application for sync. Try submitting again.'
            : 'Could not save the draft. Try saving again.';
      });
      return;
    }
    notifyCertificationDraftStatusChanged();
    if (!mounted) return;
    setState(() => _saving = false);
    if (closeAfterSave) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) =>
            CertificationRegistrationSuccessDialog(subject: _subject),
      );
      if (mounted) Navigator.pop(context);
      return;
    }
    Navigator.pop(context, true);
  }

  Map<String, dynamic> _payload() => {
    'operationId': widget.operation.id,
    'accountStatus': _hasAccount ? 'EXISTS' : 'NEW',
    'account': {
      if (_hasAccount)
        'username': canonicalAccountIdentifier(_existingAccountValue),
      if (!_hasAccount && _accountIdentityValue.text.trim().isNotEmpty)
        'identityType': _accountIdentityType,
      if (!_hasAccount && _accountIdentityValue.text.trim().isNotEmpty)
        'identityValue': normalizeIdentifier(_accountIdentityValue.text),
      if (!_hasAccount) 'firstName': _accountFirstName.text.trim(),
      if (!_hasAccount && _accountMiddleName.text.trim().isNotEmpty)
        'middleName': _accountMiddleName.text.trim(),
      if (!_hasAccount) 'lastName': _accountLastName.text.trim(),
      if (!_hasAccount && CertificationV2Phone.hasValue(_accountPhone.text))
        'phone': CertificationV2Phone.canonical(_accountPhone.text),
      if (!_hasAccount && _accountEmail.text.trim().isNotEmpty)
        'email': _accountEmail.text.trim(),
      if (!_hasAccount) 'sex': _accountSex,
      if (!_hasAccount) 'ageGroup': _accountAgeGroup,
    },
    if (_hasProfile && _hasProfileIdentifier)
      'partyIdentifiers': _partyIdentifiers,
    if (!_hasProfile || !_hasProfileIdentifier) 'party': _newPartyPayload,
    'partyExists': _hasProfile,
    if (_isProducer)
      'producer': {
        'totalAreaAcres': _totalAreaAcres,
        if (_producerPhoto != null)
          'picture': {
            'documentName': _producerPhoto!.fileName,
            'documentMimeType': _producerPhoto!.mimeType,
            'documentBase64': _producerPhoto!.base64String,
          },
        'farms': _farms.map((farm) => farm.toPayload()).toList(),
        'belongsToAmcos': _belongsToAmcos,
        if (_belongsToAmcos && _amcosId != null) 'primaryAmcosId': _amcosId,
      }
    else
      'warehouse': {
        'rows': _warehouses.map((warehouse) => warehouse.toPayload()).toList(),
      },
    'attributes': [
      for (final entry in _dynamicControllers.entries)
        if (entry.value.text.trim().isNotEmpty)
          {'fieldCode': entry.key, 'valueText': entry.value.text.trim()},
      for (final entry in _applicationDocumentFiles.entries)
        if (entry.value != null)
          {
            'fieldCode': entry.key,
            'documentBase64': entry.value!.base64String,
            'documentName': entry.value!.fileName,
            'documentMimeType': entry.value!.mimeType,
            'documentSizeBytes': entry.value!.fileSize,
          },
    ],
    'validationState': 'PENDING_SYNC_VALIDATION',
  };

  Map<String, dynamic> get _partyIdentifiers => {
    if (_identityType == 'NIDA')
      'nin': normalizeIdentifier(_identityNumber.text),
    if (_identityType == 'TIN')
      'tinNumber': normalizeIdentifier(_identityNumber.text),
    if (_identityType == 'BRELA')
      'businessRegistrationNumber': _identityNumber.text.trim(),
  };

  String get _profileFullName => [
    _profileFirstName.text.trim(),
    _profileMiddleName.text.trim(),
    _profileLastName.text.trim(),
  ].where((name) => name.isNotEmpty).join(' ');

  Map<String, dynamic> get _newPartyPayload => {
    'partyType': _partyType,
    'legalName': _partyType == 'COMPANY'
        ? _businessName.text.trim()
        : _profileFullName,
    'tradingName': _partyType == 'COMPANY'
        ? _tradingName.text.trim()
        : _profileFullName,
    if (_partyType == 'COMPANY')
      'businessRegistrationNumber': _brelaNumber.text.trim(),
    if (_profileEmail.text.trim().isNotEmpty)
      'email': _profileEmail.text.trim(),
    'phoneNumber': CertificationV2Phone.canonical(_profilePhone.text),
    if (CertificationV2Phone.hasValue(_alternatePhone.text))
      'alternatePhoneNumber': CertificationV2Phone.canonical(
        _alternatePhone.text,
      ),
    'physicalAddress': _profileAddress.text.trim(),
    ..._profileLocation,
    if (_tinNumber.text.trim().isNotEmpty)
      'tinNumber': normalizeIdentifier(_tinNumber.text),
    if (_partyType == 'INDIVIDUAL' && _ninNumber.text.trim().isNotEmpty)
      'nin': normalizeIdentifier(_ninNumber.text),
    'documents': _partyDocuments,
  };

  Map<String, dynamic> get _profileLocation {
    final village = _villages.where((item) => item.id == _profileVillageId);
    if (village.isEmpty) {
      return {'wardId': _profileWardId, 'villageId': _profileVillageId};
    }
    final location = village.first.data;
    return {
      'regionId': location['regionId'],
      'districtId': location['districtId'],
      'councilId': location['councilId'],
      'wardId': _profileWardId,
      'villageId': _profileVillageId,
    };
  }

  List<Map<String, dynamic>> get _partyDocuments =>
      _documentFiles.entries.where((entry) => entry.value != null).map((entry) {
        final file = entry.value!;
        return {
          'documentCode': entry.key,
          'documentName': file.fileName,
          'requiredDocumentCode': entry.key,
          'fileName': file.fileName,
          'contentType': file.mimeType,
          'fileContentBase64': file.base64String,
        };
      }).toList();

  double get _totalAreaAcres => _farms.fold(
    0,
    (total, farm) =>
        total +
        (farm.areaUnit == 'HECTARES'
            ? farm.areaValue * 2.47105
            : farm.areaValue),
  );

  @override
  void dispose() {
    for (final field in [
      ..._draftControllers.values,
      ..._dynamicControllers.values,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  GlobalKey _anchorFor(String target) =>
      _anchors.putIfAbsent(target, () => GlobalKey());

  Future<void> _showIssueSheet() async {
    final issues = _collectIssues();
    if (issues.isEmpty) return;
    final selected = await showCustomBottomSheet<RegistrationIssue>(
      context: context,
      child: RegistrationIssuesSheet(issues: issues, stepLabels: _stepLabels),
    );
    if (!mounted || selected == null) return;
    await _moveTo(selected.step, anchor: selected.target);
  }

  @override
  Widget build(BuildContext context) {
    final allIssues = _collectIssues();
    final issues = _submitted ? allIssues : <RegistrationIssue>[];
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: _step == 0 ? 'Close registration' : 'Previous step',
          onPressed: _saving || _transitioning || _submitting
              ? null
              : _step == 0
              ? () => Navigator.pop(context)
              : () => _moveTo(_step - 1),
        ),
        title: Text('Register $_subject'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (widget.draft?['status'] == 'NEEDS_CORRECTION' &&
                (widget.draft?['error_detail']?.toString().trim().isNotEmpty ??
                    false))
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color: Colors.red.shade700,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.draft!['error_detail'].toString(),
                        style: TextStyle(
                          color: Colors.red.shade900,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            HorizontalStepperWidget(
              onStepSelected: _saving || _transitioning || _submitting
                  ? null
                  : (step) => _moveTo(step),
            ),
            Expanded(
              child: RegistrationIssueScope(
                anchorFor: _anchorFor,
                showAll: _submitted,
                issues: {
                  for (final issue in allIssues) issue.target: issue.message,
                },
                child: IndexedStack(
                  index: _step,
                  sizing: StackFit.expand,
                  children: [
                    ExcludeFocus(excluding: _step != 0, child: _accountStep()),
                    ExcludeFocus(excluding: _step != 1, child: _profileStep()),
                    ExcludeFocus(excluding: _step != 2, child: _siteStep()),
                    ExcludeFocus(
                      excluding: _step != 3,
                      child: _detailsStep(issues),
                    ),
                  ],
                ),
              ),
            ),
            if (_actionError case final message?)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            RegistrationNavigationBar(
              step: _step,
              busy: _saving || _transitioning || _submitting,
              submitting: _submitting,
              savingDraft: _saving && !_submitting,
              onSaveDraft: _saveDraft,
              onContinue: _next,
            ),
          ],
        ),
      ),
    );
  }

  Widget _accountStep() => RegistrationAccountStep(
    subject: _subject,
    hasAccount: _hasAccount,
    username: _username,
    existingEmail: _existingEmail,
    useEmail: _useExistingEmail,
    onContactTypeChanged: (useEmail) {
      FocusManager.instance.primaryFocus?.unfocus();
      if (!useEmail && _username.text.trim().isEmpty) _username.text = '255';
      setState(() => _useExistingEmail = useEmail);
    },
    email: _accountEmail,
    phone: _accountPhone,
    identityType: _accountIdentityType,
    identityValue: _accountIdentityValue,
    firstName: _accountFirstName,
    middleName: _accountMiddleName,
    lastName: _accountLastName,
    sex: _accountSex,
    ageGroup: _accountAgeGroup,
    onChoiceChanged: (value) => setState(() => _hasAccount = value),
    onIdentityTypeChanged: (value) =>
        setState(() => _accountIdentityType = value),
    onSexChanged: (value) => setState(() => _accountSex = value),
    onAgeGroupChanged: (value) => setState(() => _accountAgeGroup = value),
  );
  Widget _profileStep() => RegistrationProfileStep(
    subject: _subject,
    operation: widget.operation,
    hasProfile: _hasProfile,
    hasProfileIdentifier: _hasProfileIdentifier,
    identityType: _identityType,
    identityNumber: _identityNumber,
    partyType: _partyType,
    firstName: _profileFirstName,
    middleName: _profileMiddleName,
    lastName: _profileLastName,
    businessName: _businessName,
    tradingName: _tradingName,
    tinNumber: _tinNumber,
    ninNumber: _ninNumber,
    brelaNumber: _brelaNumber,
    email: _profileEmail,
    phone: _profilePhone,
    alternatePhone: _alternatePhone,
    address: _profileAddress,
    wardId: _profileWardId,
    villageId: _profileVillageId,
    villages: _villages,
    wards: _wards,
    documents: _documents,
    documentFiles: _documentFiles,
    onChoiceChanged: (value) => setState(() {
      _hasProfile = value;
      _hasProfileIdentifier = value;
      if (!_isProducer) _identityType = 'TIN';
    }),
    onProfileIdentifierChanged: (value) => setState(() {
      _hasProfileIdentifier = value;
      if (!_isProducer) _identityType = 'TIN';
    }),
    onIdentityTypeChanged: (value) =>
        setState(() => _identityType = !_isProducer ? 'TIN' : value),
    onPartyTypeChanged: (value) => setState(() => _partyType = value),
    onWardChanged: (value) => setState(() {
      _profileWardId = value;
      _profileVillageId = null;
    }),
    onVillageChanged: (value) => setState(() => _profileVillageId = value),
    onDocumentsChanged: (files) => setState(() => _documentFiles = files),
    requireTin: !_isProducer,
  );
  Widget _siteStep() => RegistrationSiteStep(
    editorKey: _siteEditor,
    draftValues: _siteDraft,
    onEditorChanged: _refreshIssues,
    operation: widget.operation,
    isProducer: _isProducer,
    crops: _crops,
    villages: _villages,
    wards: _wards,
    farms: _farms,
    onFarmsChanged: (farms) => setState(() {
      _farms = farms;
    }),
    warehouses: _warehouses,
    warehouseActivities: _warehouseActivities,
    onWarehousesChanged: (warehouses) => setState(() {
      _warehouses = warehouses;
    }),
  );
  Widget _detailsStep(
    List<RegistrationIssue> issues,
  ) => RegistrationOperationDetailsStep(
    issueSummary: issues.isEmpty
        ? null
        : Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _submitting || _saving ? null : _showIssueSheet,
              icon: const Icon(Icons.error_outline),
              label: Text(
                'Review ${issues.length} ${issues.length == 1 ? 'item' : 'items'} to submit',
              ),
            ),
          ),
    operationName: widget.operation.name,
    operationId: widget.operation.id,
    amcos: _amcos,
    amcosId: _amcosId,
    dynamicFields: _dynamicFields,
    dynamicControllers: _dynamicControllers,
    documentFields: _requiredDocumentFields,
    documentFiles: _applicationDocumentFiles,
    isProducer: _isProducer,
    producerPhoto: _producerPhoto,
    belongsToAmcos: _belongsToAmcos,
    warehouses: _warehouses,
    wards: _wards,
    warehouseActivities: _warehouseActivities,
    onAmcosChanged: (value) => setState(() => _amcosId = value),
    onBelongsToAmcosChanged: (value) => setState(() {
      _belongsToAmcos = value;
      if (!value) _amcosId = null;
    }),
    onDocumentsChanged: (files) =>
        setState(() => _applicationDocumentFiles = files),
    onProducerPhotoChanged: (photo) => setState(() => _producerPhoto = photo),
  );
}
