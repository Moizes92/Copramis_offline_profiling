import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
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
  final _identityNumber = TextEditingController();
  final _fullName = TextEditingController();
  final _profilePhone = TextEditingController();
  final _siteName = TextEditingController();
  final _cropsOrActivities = TextEditingController();
  final _operationNotes = TextEditingController();
  final _dynamicControllers = <String, TextEditingController>{};

  int _step = 0;
  bool _hasAccount = false;
  bool _hasProfile = false;
  bool _saving = false;
  String _identityType = 'NIDA';
  String? _wardId;
  String? _amcosId;
  List<RegistrationReferenceOption> _amcos = const [];
  List<RegistrationReferenceOption> _dynamicFields = const [];
  List<RegistrationReferenceOption> _crops = const [];
  List<RegistrationReferenceOption> _villages = const [];
  List<ProducerFarmDraft> _farms = const [];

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
    ]);
    final amcos = _toOptions(payloads[0], const ['amcos']);
    final fields = _toOptions(payloads[1], const ['fieldSpecs', 'fields']);
    final crops = _toOptions(payloads[2], const ['crops']);
    final villages = _toOptions(payloads[3], const ['villages']);
    if (!mounted) return;
    setState(() {
      _amcos = amcos;
      _dynamicFields = fields;
      _crops = crops;
      _villages = villages;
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
      );
    }).toList();
  }

  List<dynamic>? _firstList(Map<String, dynamic> payload, List<String> keys) {
    for (final key in keys) {
      if (payload[key] is List) return payload[key] as List;
    }
    return null;
  }

  void _next() {
    if (!_isCurrentStepValid()) return;
    if (_step == 3) {
      _saveDraft();
      return;
    }
    _moveTo(_step + 1);
  }

  void _back() => _moveTo(_step - 1);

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
            : _username.text.trim().isEmpty ||
                  _accountEmail.text.trim().isEmpty ||
                  _accountPhone.text.trim().isEmpty,
      1 =>
        _hasProfile
            ? _identityNumber.text.trim().isEmpty
            : _fullName.text.trim().isEmpty ||
                  _profilePhone.text.trim().isEmpty,
      2 =>
        _isProducer
            ? _farms.isEmpty
            : _wardId == null || _siteName.text.trim().isEmpty,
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

  Future<void> _saveDraft() async {
    setState(() => _saving = true);
    await _repository.saveDraft(
      operationId: widget.operation.id,
      registrationType: _isProducer ? 'PRODUCER' : 'WAREHOUSE_OWNER',
      payload: _payload(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Registration saved for sync.')),
    );
    Navigator.pop(context);
  }

  Map<String, dynamic> _payload() => {
    'operationId': widget.operation.id,
    'account': {
      'existing': _hasAccount,
      'username': _username.text.trim(),
      if (!_hasAccount) 'email': _accountEmail.text.trim(),
      if (!_hasAccount) 'phone': _accountPhone.text.trim(),
      if (!_hasAccount) 'provisioning': 'INVITE_ON_SYNC',
    },
    'profile': {
      'existing': _hasProfile,
      if (_hasProfile) 'identityType': _identityType,
      if (_hasProfile) 'identityNumber': _identityNumber.text.trim(),
      if (!_hasProfile) 'fullName': _fullName.text.trim(),
      if (!_hasProfile) 'phone': _profilePhone.text.trim(),
    },
    'wardId': _wardId,
    if (_isProducer)
      'producer': {
        'totalAreaAcres': _totalAreaAcres,
        'farms': _farms.map((farm) => farm.toPayload()).toList(),
      }
    else
      'warehouse': {
        'name': _siteName.text.trim(),
        'activities': _cropsOrActivities.text.trim(),
      },
    if (_amcosId != null) 'amcosId': _amcosId,
    'dynamicFields': {
      for (final entry in _dynamicControllers.entries)
        entry.key: entry.value.text.trim(),
    },
    'operationDetails': _operationNotes.text.trim(),
    'validationState': 'PENDING_SYNC_VALIDATION',
  };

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
      _identityNumber,
      _fullName,
      _profilePhone,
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
            onBack: _step == 0 ? null : _back,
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
    onChoiceChanged: (value) => setState(() => _hasAccount = value),
  );
  Widget _profileStep() => RegistrationProfileStep(
    subject: _subject,
    hasProfile: _hasProfile,
    identityType: _identityType,
    identityNumber: _identityNumber,
    fullName: _fullName,
    phone: _profilePhone,
    onChoiceChanged: (value) => setState(() => _hasProfile = value),
    onIdentityTypeChanged: (value) => setState(() => _identityType = value),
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
    onAmcosChanged: (value) => setState(() => _amcosId = value),
  );
}
