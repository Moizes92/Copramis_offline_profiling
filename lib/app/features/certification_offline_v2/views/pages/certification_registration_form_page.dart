import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/certification_registration_setup.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:flutter/material.dart';

class CertificationRegistrationFormPage extends StatefulWidget {
  const CertificationRegistrationFormPage({super.key, required this.setup, this.initialPayload});
  final CertificationRegistrationSetup setup;
  final Map<String, dynamic>? initialPayload;
  @override
  State<CertificationRegistrationFormPage> createState() => _CertificationRegistrationFormPageState();
}

class _CertificationRegistrationFormPageState extends State<CertificationRegistrationFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _siteName = TextEditingController();
  String? _wardId;
  bool _saving = false;

  bool get _isProducer => widget.setup.operation.registrationType == OfflineRegistrationType.producer;
  @override
  void initState() {
    super.initState();
    final payload = widget.initialPayload;
    if (payload == null) return;
    _name.text = payload['name'] as String? ?? '';
    _phone.text = payload['phone'] as String? ?? '';
    _wardId = payload['wardId'] as String?;
    final site = _isProducer ? payload['farm'] : payload['warehouse'];
    _siteName.text = site is Map ? site['name'] as String? ?? '' : '';
  }
  @override
  void dispose() { _name.dispose(); _phone.dispose(); _siteName.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_isProducer ? 'Register Producer' : 'Register Warehouse Owner')),
    body: SafeArea(child: Form(key: _formKey, child: ListView(padding: const EdgeInsets.all(20), children: [
      Text(widget.setup.operation.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
      const SizedBox(height: 4),
      Text('Draft is saved under this operation only.', style: const TextStyle(color: AppTheme.textSecondary)),
      const SizedBox(height: 24),
      if (widget.setup.profileChoice == ProfileChoice.newProfile) ...[
        TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Full name or business name'), validator: _required),
        const SizedBox(height: 14),
        TextFormField(controller: _phone, decoration: const InputDecoration(labelText: 'Phone number'), keyboardType: TextInputType.phone, validator: _required),
        const SizedBox(height: 14),
      ],
      DropdownButtonFormField<String>(initialValue: _wardId, decoration: const InputDecoration(labelText: 'Permitted ward'), items: List.generate(widget.setup.operation.wardIds.length, (index) => DropdownMenuItem(value: widget.setup.operation.wardIds[index], child: Text(index < widget.setup.operation.wardNames.length ? widget.setup.operation.wardNames[index] : 'Ward ${index + 1}'))), onChanged: (value) => setState(() => _wardId = value), validator: (value) => value == null ? 'Select a permitted ward' : null),
      const SizedBox(height: 14),
      TextFormField(controller: _siteName, decoration: InputDecoration(labelText: _isProducer ? 'Farm name' : 'Warehouse name'), validator: _required),
      const SizedBox(height: 14),
      TextFormField(decoration: InputDecoration(labelText: _isProducer ? 'Crops / farm details' : 'Warehouse activity / details'), maxLines: 3),
      const SizedBox(height: 28),
      FilledButton(onPressed: _saving ? null : _saveDraft, child: Text(_saving ? 'Saving...' : 'Save draft')),
    ]))),
  );

  String? _required(String? value) => value == null || value.trim().isEmpty ? 'This field is required' : null;
  Future<void> _saveDraft() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    await CertificationV2LocalRepository().saveDraft(
      operationId: widget.setup.operation.id,
      registrationType: _isProducer ? 'PRODUCER' : 'WAREHOUSE_OWNER',
      payload: {
        'operationId': widget.setup.operation.id,
        'profileChoice': widget.setup.profileChoice.name,
        'accountChoice': widget.setup.accountChoice.name,
        'identityNumber': widget.setup.identityNumber,
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'wardId': _wardId,
        if (_isProducer) 'farm': {'name': _siteName.text.trim()} else 'warehouse': {'name': _siteName.text.trim()},
      },
    );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Draft saved for this operation.')));
  }
}
