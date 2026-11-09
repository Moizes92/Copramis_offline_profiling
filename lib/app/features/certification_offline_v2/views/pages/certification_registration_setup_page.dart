import 'package:copramis_tool/app/core/services/file/file_upload_service.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/party_document_requirement.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/producer_farm_draft.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/account_step.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/operation_details_step.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/profile_step.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/site_step.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
import 'package:copramis_tool/app/shared/state/stepper_state.dart';
import 'package:copramis_tool/app/shared/widgets/navigation/horizontal_stepper_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Coordinates the registration stepper; individual steps live in focused widgets.
class CertificationRegistrationSetupPage extends ConsumerStatefulWidget {
  const CertificationRegistrationSetupPage({
    super.key,
    required this.operation,
  });
  final OfflineOperation operation;

  @override
  ConsumerState<CertificationRegistrationSetupPage> createState() =>
      _CertificationRegistrationSetupPageState();
}

class _CertificationRegistrationSetupPageState
    extends ConsumerState<CertificationRegistrationSetupPage> {
  final _repository = CertificationV2LocalRepository();
  final _pageController = PageController();
  final _username = TextEditingController();
  final _accountEmail = TextEditingController();
  final _accountPhone = TextEditingController();
  final _accountIdentityValue = TextEditingController();
  final _accountFirstName = TextEditingController();
  final _accountMiddleName = TextEditingController();
  final _accountLastName = TextEditingController();
  final _identityNumber = TextEditingController();
  final _fullName = TextEditingController();
  final _profilePhone = TextEditingController();
  final _lastName = TextEditingController();
  final _businessName = TextEditingController();
  final _tradingName = TextEditingController();
  final _tinNumber = TextEditingController();
  final _ninNumber = TextEditingController();
  final _brelaNumber = TextEditingController();
  final _profileEmail = TextEditingController();
  final _alternatePhone = TextEditingController();
  final _profileAddress = TextEditingController();
  final _siteName = TextEditingController();
  final _cropsOrActivities = TextEditingController();
  final _operationNotes = TextEditingController();
  final _dynamicControllers = <String, TextEditingController>{};

  int _step = 0;
  bool _hasAccount = false;
  bool _hasProfile = false;
  bool _saving = false;
  String _identityType = 'NIDA';
  String _accountIdentityType = 'NIN';
  String _partyType = 'INDIVIDUAL';
  bool _hasTin = false;
  String? _wardId;
  String? _profileWardId;
  String? _profileVillageId;
  String? _amcosId;
  bool _belongsToAmcos = false;
  List<RegistrationReferenceOption> _amcos = const [];
  List<RegistrationReferenceOption> _dynamicFields = const [];
  List<RegistrationReferenceOption> _crops = const [];
  List<RegistrationReferenceOption> _villages = const [];
  List<ProducerFarmDraft> _farms = const [];
  List<PartyDocumentRequirement> _documents = const [];
  Map<String, FileUploadResult?> _documentFiles = const {};
  String? _draftId;

  bool get _isProducer =>
      widget.operation.registrationType == OfflineRegistrationType.producer;
  String get _subject => _isProducer ? 'Producer' : 'Warehouse Owner';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(stepperProvider.notifier).initializeSteps([
        const StepData(label: 'Account', stepNumber: 1),
        const StepData(label: 'Profile', stepNumber: 2),
        StepData(label: _isProducer ? 'Farm' : 'Warehouse', stepNumber: 3),
        const StepData(label: 'Details', stepNumber: 4),
      ]);
    });
    _loadOperationReferences();
  }

  Future<void> _loadOperationReferences() async {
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
    ]);
    final amcos = _toOptions(payloads[0], const ['amcos']);
    final fields = _toOptions(payloads[1], const ['fieldSpecs', 'fields']);
    final crops = _toOptions(payloads[2], const ['crops']);
    final villages = _toOptions(payloads[3], const ['villages']);
    final documents = _toDocuments(payloads[4]);
    if (!mounted) return;
    setState(() {
      _amcos = amcos;
      _dynamicFields = fields;
      _crops = crops;
      _villages = villages;
      _documents = documents;
      for (final field in fields) {
        _dynamicControllers.putIfAbsent(field.id, TextEditingController.new);
      }
    });
  }

  List<RegistrationReferenceOption> _toOptions(
    dynamic payload,
    List<String> keys,
  ) {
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
        id: '${value['id'] ?? value['fieldCode'] ?? value['code'] ?? value['name']}',
        label:
            '${value['label'] ?? value['name'] ?? value['displayName'] ?? value['code']}',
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

  void _next() {
    if (!_isCurrentStepValid()) return;
    if (_step == 3) {
      _saveDraft(status: 'READY_TO_SYNC', closeAfterSave: true);
      return;
    }
    _moveTo(_step + 1);
  }

  void _moveTo(int target) {
    setState(() => _step = target);
    ref.read(stepperProvider.notifier).goToStep(target + 1);
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  bool _isCurrentStepValid() {
    final missing = switch (_step) {
      0 =>
        _hasAccount
            ? _username.text.trim().isEmpty
            : _accountIdentityValue.text.trim().isEmpty ||
                  _accountFirstName.text.trim().isEmpty ||
                  _accountLastName.text.trim().isEmpty ||
                  (_accountEmail.text.trim().isEmpty &&
                      _accountPhone.text.trim().isEmpty),
      1 =>
        _hasProfile ? _identityNumber.text.trim().isEmpty : _newProfileMissing,
      2 =>
        _isProducer
            ? _farms.isEmpty
            : _wardId == null || _siteName.text.trim().isEmpty,
      3 => _isProducer && _belongsToAmcos && _amcosId == null,
      _ => false,
    };
    if (!missing) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Complete the required fields to continue.'),
      ),
    );
    return false;
  }

  bool get _newProfileMissing {
    final requiredDocuments = _documents.where(
      (document) => document.partyType == _partyType && document.required,
    );
    final documentsMissing = requiredDocuments.any(
      (document) => _documentFiles[document.code] == null,
    );
    final commonMissing =
        _profilePhone.text.trim().isEmpty ||
        _profileWardId == null ||
        _profileVillageId == null;
    if (_partyType == 'COMPANY') {
      return commonMissing ||
          _businessName.text.trim().isEmpty ||
          _tradingName.text.trim().isEmpty ||
          _tinNumber.text.trim().isEmpty ||
          _brelaNumber.text.trim().isEmpty ||
          documentsMissing;
    }
    return commonMissing ||
        _fullName.text.trim().isEmpty ||
        _lastName.text.trim().isEmpty ||
        (_hasTin
            ? _tinNumber.text.trim().isEmpty
            : _ninNumber.text.trim().isEmpty) ||
        documentsMissing;
  }

  Future<void> _saveDraft({
    String status = 'DRAFT',
    bool closeAfterSave = false,
  }) async {
    setState(() => _saving = true);
    _draftId = await _repository.saveDraft(
      operationId: widget.operation.id,
      registrationType: _isProducer ? 'PRODUCER' : 'WAREHOUSE_OWNER',
      payload: _payload(),
      clientItemId: _draftId,
      status: status,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          closeAfterSave
              ? 'Registration is ready to sync.'
              : 'Draft saved on this device.',
        ),
      ),
    );
    if (closeAfterSave) Navigator.pop(context);
  }

  Map<String, dynamic> _payload() => {
    'operationId': widget.operation.id,
    'accountStatus': _hasAccount ? 'EXISTS' : 'NEW',
    'account': {
      if (_hasAccount) 'username': _username.text.trim(),
      if (!_hasAccount) 'identityType': _accountIdentityType,
      if (!_hasAccount) 'identityValue': _accountIdentityValue.text.trim(),
      if (!_hasAccount) 'firstName': _accountFirstName.text.trim(),
      if (!_hasAccount && _accountMiddleName.text.trim().isNotEmpty)
        'middleName': _accountMiddleName.text.trim(),
      if (!_hasAccount) 'lastName': _accountLastName.text.trim(),
      if (!_hasAccount && _accountPhone.text.trim().isNotEmpty)
        'phone': _accountPhone.text.trim(),
      if (!_hasAccount && _accountEmail.text.trim().isNotEmpty)
        'email': _accountEmail.text.trim(),
    },
    if (_hasProfile) 'partyIdentifiers': _partyIdentifiers,
    if (!_hasProfile) 'party': _newPartyPayload,
    'wardId': _wardId,
    if (_isProducer)
      'producer': {
        'totalAreaAcres': _totalAreaAcres,
        'farms': _farms.map((farm) => farm.toPayload()).toList(),
        'belongsToAmcos': _belongsToAmcos,
        if (_belongsToAmcos) 'primaryAmcosId': _amcosId,
      }
    else
      'warehouse': {
        'name': _siteName.text.trim(),
        'activities': _cropsOrActivities.text.trim(),
      },
    'attributes': [
      for (final entry in _dynamicControllers.entries)
        if (entry.value.text.trim().isNotEmpty)
          {'fieldCode': entry.key, 'valueText': entry.value.text.trim()},
    ],
    'operationDetails': _operationNotes.text.trim(),
    'validationState': 'PENDING_SYNC_VALIDATION',
  };

  Map<String, dynamic> get _partyIdentifiers => {
    if (_identityType == 'NIDA') 'nin': _identityNumber.text.trim(),
    if (_identityType == 'TIN') 'tinNumber': _identityNumber.text.trim(),
    if (_identityType == 'BRELA')
      'businessRegistrationNumber': _identityNumber.text.trim(),
  };

  Map<String, dynamic> get _newPartyPayload => {
    'partyType': _partyType,
    'legalName': _partyType == 'COMPANY'
        ? _businessName.text.trim()
        : '${_fullName.text.trim()} ${_lastName.text.trim()}'.trim(),
    'tradingName': _partyType == 'COMPANY'
        ? _tradingName.text.trim()
        : '${_fullName.text.trim()} ${_lastName.text.trim()}'.trim(),
    if (_partyType == 'COMPANY')
      'businessRegistrationNumber': _brelaNumber.text.trim(),
    if (_profileEmail.text.trim().isNotEmpty)
      'email': _profileEmail.text.trim(),
    'phoneNumber': _profilePhone.text.trim(),
    if (_alternatePhone.text.trim().isNotEmpty)
      'alternatePhoneNumber': _alternatePhone.text.trim(),
    'physicalAddress': _profileAddress.text.trim(),
    ..._profileLocation,
    if (_hasTin) 'tinNumber': _tinNumber.text.trim(),
    if (!_hasTin) 'nin': _ninNumber.text.trim(),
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
    _pageController.dispose();
    for (final field in [
      _username,
      _accountEmail,
      _accountPhone,
      _accountIdentityValue,
      _accountFirstName,
      _accountMiddleName,
      _accountLastName,
      _identityNumber,
      _fullName,
      _profilePhone,
      _lastName,
      _businessName,
      _tradingName,
      _tinNumber,
      _ninNumber,
      _brelaNumber,
      _profileEmail,
      _alternatePhone,
      _profileAddress,
      _siteName,
      _cropsOrActivities,
      _operationNotes,
      ..._dynamicControllers.values,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Register $_subject')),
    body: SafeArea(
      child: Column(
        children: [
          const HorizontalStepperWidget(),
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _accountStep(),
                _profileStep(),
                _siteStep(),
                _detailsStep(),
              ],
            ),
          ),
          RegistrationNavigationBar(
            step: _step,
            saving: _saving,
            onSaveDraft: _saveDraft,
            onContinue: _next,
          ),
        ],
      ),
    ),
  );

  Widget _accountStep() => RegistrationAccountStep(
    subject: _subject,
    hasAccount: _hasAccount,
    username: _username,
    email: _accountEmail,
    phone: _accountPhone,
    identityType: _accountIdentityType,
    identityValue: _accountIdentityValue,
    firstName: _accountFirstName,
    middleName: _accountMiddleName,
    lastName: _accountLastName,
    onChoiceChanged: (value) => setState(() => _hasAccount = value),
    onIdentityTypeChanged: (value) =>
        setState(() => _accountIdentityType = value),
  );
  Widget _profileStep() => RegistrationProfileStep(
    subject: _subject,
    operation: widget.operation,
    hasProfile: _hasProfile,
    identityType: _identityType,
    identityNumber: _identityNumber,
    partyType: _partyType,
    hasTin: _hasTin,
    firstName: _fullName,
    lastName: _lastName,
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
    documents: _documents,
    documentFiles: _documentFiles,
    onChoiceChanged: (value) => setState(() => _hasProfile = value),
    onIdentityTypeChanged: (value) => setState(() => _identityType = value),
    onPartyTypeChanged: (value) => setState(() => _partyType = value),
    onHasTinChanged: (value) => setState(() {
      _hasTin = value;
      if (!value) {
        _partyType = 'INDIVIDUAL';
        _tinNumber.clear();
      }
    }),
    onWardChanged: (value) => setState(() {
      _profileWardId = value;
      _profileVillageId = null;
    }),
    onVillageChanged: (value) => setState(() => _profileVillageId = value),
    onDocumentsChanged: (files) => setState(() => _documentFiles = files),
  );
  Widget _siteStep() => RegistrationSiteStep(
    operation: widget.operation,
    isProducer: _isProducer,
    wardId: _wardId,
    siteName: _siteName,
    cropsOrActivities: _cropsOrActivities,
    onWardChanged: (value) => setState(() => _wardId = value),
    crops: _crops,
    villages: _villages,
    farms: _farms,
    onFarmsChanged: (farms) => setState(() => _farms = farms),
  );
  Widget _detailsStep() => RegistrationOperationDetailsStep(
    operationName: widget.operation.name,
    amcos: _amcos,
    amcosId: _amcosId,
    dynamicFields: _dynamicFields,
    dynamicControllers: _dynamicControllers,
    notes: _operationNotes,
    belongsToAmcos: _belongsToAmcos,
    onAmcosChanged: (value) => setState(() => _amcosId = value),
    onBelongsToAmcosChanged: (value) => setState(() {
      _belongsToAmcos = value;
      if (!value) _amcosId = null;
    }),
  );
}
